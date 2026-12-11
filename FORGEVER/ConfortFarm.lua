local _, ns = ...

-- Compteur de farm : ce que tu ramasses depuis que tu l'as allumé, en or et en or par heure. Les pièces, les objets au
-- prix de l'hôtel des ventes (sa commission retirée), et le reste (objets gris, objets liés, armes et armures blanches
-- ou vertes) au prix du marchand.
-- Il s'allume et se coupe d'un clic, comme un sort : une macro « /wfo farm » posée sur ta barre d'action, dont l'image
-- change selon qu'il tourne ou non. Il ne fait que compter : rien n'est ramassé ni vendu à ta place.

local ON_ICON, OFF_ICON = "INV_Misc_Coin_02", "INV_Misc_Coin_04" -- tas de pièces d'or, tas de pièces d'argent
local BODY, KEEP, AWAY = "/wfo farm", 10, 600 -- macro ; farms gardés ; déconnexion plus longue : le farm est fini
local farm, win, tick, last, purse, gain, looted

local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function char() return ns.ConfortChar() end
local function clock(s)
  s = math.max(0, math.floor(s))
  local h, m = math.floor(s / 3600), math.floor(s / 60) % 60
  return h > 0 and string.format("%d:%02d:%02d", h, m, s % 60) or string.format("%d:%02d", m, s % 60)
end
-- « 15 po/h », « 3,4 po/h », « 45 pa/h » ; rien la première minute (un seul objet y vaudrait des centaines de po)
local function speed(copper, secs)
  if secs < 60 then return nil end
  local h = copper * 3600 / secs
  if h >= 100000 then
    local n = math.floor(h / 10000 + 0.5)
    return (BreakUpLargeNumbers and BreakUpLargeNumbers(n) or n) .. ns.FrEn(" po/h", " g/h")
  elseif h >= 10000 then
    local t = string.format("%.1f", h / 10000)
    return ns.FrEn((t:gsub("%.", ",")) .. " po/h", t .. " g/h")
  end
  return math.floor(h / 100 + 0.5) .. ns.FrEn(" pa/h", " s/h")
end

---------------------------------------------------------------------------
-- Valeur du butin
---------------------------------------------------------------------------
-- Prix d'un objet, vrai si c'est celui de l'hôtel des ventes, vrai s'il s'y vend mais qu'on n'en connaît pas le prix.
-- Rien tant que le jeu ne connaît pas l'objet.
-- Armes et armures blanches ou vertes : toujours le marchand (choix de l'utilisateur, 11/12/2026 ; elles restent souvent
-- invendues à l'hôtel des ventes). Les composants verts (essences, orbes) gardent leur prix à l'hôtel des ventes.
local function worth(id, link)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name, _, q, _, _, _, _, _, _, _, _, class, _, bind = pcall(f or function() end, id)
  if not (ok and name) then return nil end
  local sell = ns:VendorSellPrice(id) or 0
  if q == 0 or (ns.isNum(bind) and bind ~= 0 and bind ~= 2 and bind ~= 3) then return sell, false, false end
  if ns.isNum(q) and q <= 2 and (class == 2 or class == 4) then return sell, false, false end -- (Enum.ItemClass : arme, armure)
  local ah = ns.AHValue and ns:AHValue(id, link)
  if not ah then return sell, false, true end
  ah = ah * (1 - ns.AHCutRate())
  if ah > sell then return ah, true, false end
  return sell, false, false
end
local known = {} -- prix déjà cherchés, relus au bout de 30 secondes (la fenêtre, elle, se redessine chaque seconde)
local function price(x)
  local p = known[x.link]
  if not p or now() - p.t > 30 or now() < p.t then
    local each, ah, missing = worth(x.id, x.link)
    if not each then return nil end
    p = { t = now(), each = each, ah = ah, missing = missing }
    known[x.link] = p
  end
  return p.each, p.ah, p.missing
end
-- { coin, ah, vendor, total, rows (du plus cher au moins cher), unknown (objets sans prix à l'hôtel des ventes) }
local function count(f)
  local c = { coin = f.coin, ah = 0, vendor = 0, unknown = 0, rows = {} }
  for _, x in pairs(f.items) do
    local each, ah, missing = price(x)
    local v = math.floor((each or 0) * x.n + 0.5)
    if ah then c.ah = c.ah + v else c.vendor = c.vendor + v end
    if missing or not each then c.unknown = c.unknown + 1 end
    c.rows[#c.rows + 1] = { x = x, v = v }
  end
  c.total = c.coin + c.ah + c.vendor
  table.sort(c.rows, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.x.id < b.x.id end)
  return c
end

ns.LootWorth = count -- (course en donjon : la même valeur)

---------------------------------------------------------------------------
-- Bouton d'action : une macro du compte, que tu poses où tu veux
---------------------------------------------------------------------------
local function macroIndex()
  if not (GetNumMacros and GetMacroInfo) then return nil end
  local all, mine = GetNumMacros()
  local base = rawget(_G, "MAX_ACCOUNT_MACROS") or 120
  for _, r in ipairs({ { 1, all or 0 }, { base + 1, base + (mine or 0) } }) do
    for i = r[1], r[2] do
      local ok, _, _, body = pcall(GetMacroInfo, i)
      if ok and ns.isStr(body) and body:lower():find(BODY, 1, true) then return i end
    end
  end
end
-- L'image du bouton dit si le compteur tourne. Le jeu interdit de toucher aux macros en combat : repris juste après.
local function paintMacro()
  local on = farm ~= nil
  if (ns.db.farmIcon or false) == on or not calm() then return end
  local i = macroIndex()
  if i and EditMacro then pcall(EditMacro, i, nil, on and ON_ICON or OFF_ICON) end
  ns.db.farmIcon = on
end
function ns:FarmButton()
  if not calm() then ns.Notice("Pas en combat : réessaie juste après.") return end
  local i = macroIndex()
  if not i and CreateMacro then
    if (GetNumMacros() or 0) >= (rawget(_G, "MAX_ACCOUNT_MACROS") or 120) then ns.Notice("Tes macros sont au complet : supprimes-en une d'abord.") return end
    ns.db.farmIcon = farm ~= nil
    local ok, n = pcall(CreateMacro, "Farm", farm and ON_ICON or OFF_ICON, BODY, nil)
    i = ok and ns.isNum(n) and n or macroIndex()
  end
  if not (i and PickupMacro) then return end
  PickupMacro(i)
  ns.Notice("Le bouton « Farm » est sur ta souris : pose-le sur ta barre d'action.")
end

---------------------------------------------------------------------------
-- Fenêtre : l'or et l'or par heure, puis d'où il vient
---------------------------------------------------------------------------
local LINES = { { "coin", "Pièces ramassées" }, { "ah", "Hôtel des ventes" }, { "vendor", "Marchand" } }
local finish

local function tip(w)
  if not farm then return end
  local c, T = count(farm), GameTooltip
  T:SetOwner(w, "ANCHOR_BOTTOM")
  ns.TrAdd(T, "Butin de ce farm", 1, 0.82, 0)
  if #c.rows == 0 then ns.TrAdd(T, "Rien pour l'instant.", 1, 1, 1) end
  for i = 1, math.min(12, #c.rows) do
    local r = c.rows[i]
    T:AddDoubleLine(ns.Tr(r.x.link) .. " |cffffffffx" .. r.x.n .. "|r", ns.MoneyShort(r.v), 1, 1, 1, 1, 1, 1)
  end
  if #c.rows > 12 then
    local v = 0
    for i = 13, #c.rows do v = v + c.rows[i].v end
    T:AddDoubleLine(ns.Tr(ns.N(#c.rows - 12, "autre objet", "autres objets")), ns.MoneyShort(v), 0.7, 0.72, 0.78, 1, 1, 1)
  end
  if c.unknown > 0 then
    ns.TrAdd(T, "Certains objets n'ont pas de prix connu à l'hôtel des ventes : ils comptent au prix du marchand.", 0.7, 0.72, 0.78, true)
  end
  local old = char().farms
  if old and old[1] then
    T:AddLine(" "); ns.TrAdd(T, "Tes derniers farms", 1, 0.82, 0)
    for i = 1, math.min(5, #old) do
      local f = old[i]
      T:AddDoubleLine((f.zone or "?") .. " |cff9d9d9d" .. clock(f.t) .. "|r", (speed(f.v, f.t) or ns.MoneyShort(f.v)), 1, 1, 1, 1, 1, 1)
    end
  end
  ns.TrAdd(T, "Glisser : déplacer", 0.7, 0.72, 0.78)
  T:Show()
end

local function build()
  local w = ns.ConfortWindow("farm", 236, 122, 0, function() finish(true) end, { "LEFT", 24, 90 })
  local fs = ns.ConfortText
  w.icon = w:CreateTexture(nil, "ARTWORK"); w.icon:SetTexture("Interface\\Icons\\" .. ON_ICON); w.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  w.icon:SetSize(16, 16); w.icon:SetPoint("TOPLEFT", 10, -8)
  w.title:ClearAllPoints(); w.title:SetPoint("LEFT", w.icon, "RIGHT", 7, 0); w.title:SetText("Farm")
  w.right:ClearAllPoints(); w.right:SetPoint("LEFT", w.title, "RIGHT", 8, 0); ns.ConfortFont(w.right, 12)
  w.pause = ns.ConfortIconButton(w, "pause", 20); w.pause:SetPoint("TOPRIGHT", -31, -6)
  w.pause:SetScript("OnClick", function() ns:FarmPause() end)
  w.pause.Tip = function(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
    ns.TrAdd(GameTooltip, farm and farm.paused and "Reprendre" or "Mettre en pause", 1, 0.82, 0)
    GameTooltip:Show()
  end
  w.close:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Terminer ce farm", 1, 0.82, 0); GameTooltip:Show()
  end)
  w.close:SetScript("OnLeave", function() GameTooltip:Hide() end)
  w.total = fs(w, "bold", 17); w.total:SetPoint("TOPLEFT", 10, -32)
  w.speed = fs(w, "bold", 17); w.speed:SetPoint("TOPRIGHT", -10, -32); w.speed:SetJustifyH("RIGHT")
  w.line = w:CreateTexture(nil, "ARTWORK"); w.line:SetTexture("Interface\\Buttons\\WHITE8x8"); w.line:SetHeight(1)
  w.line:SetPoint("TOPLEFT", 10, -58); w.line:SetPoint("TOPRIGHT", -10, -58)
  w.rows = {}
  for i, l in ipairs(LINES) do
    local r = { name = fs(w, "regular", 12), val = fs(w, "medium", 12) }
    r.name:SetPoint("TOPLEFT", 10, -48 - i * 17); r.name:SetText(l[2])
    r.val:SetPoint("TOPRIGHT", -10, -48 - i * 17); r.val:SetJustifyH("RIGHT")
    w.rows[l[1]] = r
  end
  w:SetScript("OnEnter", tip); w:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return w
end
local function draw()
  if not farm then if win then win:Hide() end return end
  win = win or build()
  local w, c, s, a = win, count(farm), ns.Theme.skin(), ns.Theme.accent()
  w:Paint(); w.pause:Icon(farm.paused and "lecture" or "pause"); w.pause:Paint()
  w.line:SetVertexColor(s.border[1], s.border[2], s.border[3])
  w.right:SetTextColor(s.muted[1], s.muted[2], s.muted[3])
  if farm.paused then w.right:SetText("En pause") else w.right:SetText(clock(farm.t)) end
  ns.SetShownText(w.total, ns.MoneyShort(c.total)); w.total:SetTextColor(s.text[1], s.text[2], s.text[3])
  ns.SetShownText(w.speed, speed(c.total, farm.t) or ns.FrEn("… po/h", "… g/h")); w.speed:SetTextColor(a[1], a[2], a[3])
  for _, l in ipairs(LINES) do
    local r = w.rows[l[1]]
    r.name:SetTextColor(s.muted[1], s.muted[2], s.muted[3]); r.val:SetTextColor(s.text[1], s.text[2], s.text[3])
    ns.SetShownText(r.val, c[l[1]] > 0 and ns.MoneyShort(c[l[1]]) or "–")
  end
  w:Show()
end

---------------------------------------------------------------------------
-- Le compte
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local EVENTS = { "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "PLAYER_MONEY" }

local function step()
  if not farm then return end
  local t = now()
  if not farm.paused then
    farm.t = farm.t + math.max(0, t - last)
    local z = GetRealZoneText and GetRealZoneText()
    if ns.isStr(z) and z ~= "" then farm.zones[z] = (farm.zones[z] or 0) + t - last end
  end
  last, farm.at = t, time()
  draw()
end
local function run(f)
  farm, last, gain, looted = f, now(), nil, nil
  purse = GetMoney and ns.isNum(GetMoney()) and GetMoney() or nil
  char().farm = f
  for _, e in ipairs(EVENTS) do ev:RegisterEvent(e) end
  if not tick then tick = C_Timer.NewTicker(1, step) end
  local row = ns.ConfortRow("farm"); if row then row.button = "Arrêter" end
  draw(); paintMacro()
end
-- Fin du farm : gardé dans la liste des derniers ; say : le résultat, un instant à l'écran
finish = function(say)
  local f = farm or char().farm
  if farm then step() end
  farm, char().farm = nil, nil
  for _, e in ipairs(EVENTS) do ev:UnregisterEvent(e) end
  if tick then tick:Cancel(); tick = nil end
  local row = ns.ConfortRow("farm"); if row then row.button = "Démarrer" end
  draw(); paintMacro()
  if not f then return end
  local v = count(f).total
  if f.t < 60 and v == 0 then return end
  local zone, most = nil, 0
  for z, s in pairs(f.zones) do if s > most then zone, most = z, s end end
  local old = char().farms or {}
  char().farms = old
  table.insert(old, 1, { t = math.floor(f.t), v = v, zone = zone, at = time() })
  old[KEEP + 1] = nil
  if say then
    local r = speed(v, f.t)
    ns.Notice(string.format(ns.FrEn("Farm terminé : %s en %s", "Farm finished: %s in %s"), ns.MoneyShort(v), clock(f.t)) .. (r and " · " .. r or ""))
  end
end
function ns:FarmToggle()
  if farm then finish(true) else run({ t = 0, coin = 0, items = {}, zones = {}, at = time() }) end
end
function ns:FarmPause()
  if not farm then return end
  step()
  farm.paused = not farm.paused or nil
  -- (ce qui a été vendu ou dépensé pendant la pause ne compte pas)
  purse, gain, looted = GetMoney and ns.isNum(GetMoney()) and GetMoney() or nil, nil, nil
  draw()
end

-- Pièces ramassées : la somme exacte vient de la bourse, le message du jeu dit seulement que c'est du butin (et pas une
-- vente ou du courrier). Les deux arrivent dans un ordre variable, à un instant près.
local function coins(isLoot)
  local t = now()
  if gain and t - gain.t > 1.5 then gain = nil end
  if isLoot then looted = t
  else
    local m = GetMoney and GetMoney()
    if not ns.isNum(m) then return end
    if purse and m > purse then gain = { n = (gain and gain.n or 0) + m - purse, t = t } end
    purse = m
  end
  if not (gain and looted and t - looted <= 1.5) then return end
  farm.coin, gain = farm.coin + gain.n, nil
  draw()
end
-- Objet ramassé, d'après le message du jeu : ajouté à une liste ; vrai si c'en est un
function ns.LootAdd(items, msg)
  local id, link, n, _, kind = ns.LootMessage(msg)
  if not id or kind ~= "loot" then return false end -- (achat, courrier, récompense de quête, fabrication : pas du butin)
  -- (« … du singe » et « … du tigre » ont le même numéro, pas le même prix : le nom les sépare)
  local k = id .. "|" .. (link:match("|h%[(.-)%]|h") or "")
  local x = items[k]
  if x then x.n = x.n + n else items[k] = { id = id, link = link, n = n } end
  return true
end
local function item(msg) if ns.LootAdd(farm.items, msg) then draw() end end
ev:SetScript("OnEvent", function(_, event, a)
  if event == "PLAYER_ENTERING_WORLD" then
    -- Après un /reload ou une courte déconnexion, le farm reprend ; le lendemain, il est fini depuis longtemps
    C_Timer.After(2, function()
      local f = char().farm
      if farm or type(f) ~= "table" then return paintMacro() end
      if ns.isNum(f.at) and time() - f.at <= AWAY and type(f.items) == "table" and type(f.zones) == "table" then run(f) else finish(false) end
    end)
  elseif event == "PLAYER_REGEN_ENABLED" then paintMacro()
  elseif not farm or farm.paused then return
  elseif event == "CHAT_MSG_LOOT" then item(a)
  else coins(event == "CHAT_MSG_MONEY") end
end)
ev:RegisterEvent("PLAYER_ENTERING_WORLD"); ev:RegisterEvent("PLAYER_REGEN_ENABLED")

ns.ConfortDefine("butin", "Farm", {
  { key = "farm", kind = "action", button = "Démarrer", label = "Compteur de farm",
    desc = "L'or que te rapporte ton butin, et combien par heure. L'équipement gris, blanc ou vert compte au prix du marchand, le reste au prix de l'hôtel des ventes.",
    run = function(b) ns:FarmToggle(); if b and b.SetLabel then b:SetLabel(ns.ConfortRow("farm").button) end end,
    more = { { key = "farmBar", kind = "action", button = "Sur ma barre d'action", run = function() ns:FarmButton() end } } },
}, 45)

ns._Farm = { get = function() return farm, win end, count = count, known = known, speed = speed, clock = clock, step = step, macro = macroIndex } -- (tests)
