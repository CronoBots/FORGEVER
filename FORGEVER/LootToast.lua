local ADDON, ns = ...

-- Réglages : l'option elle-même existait déjà, la même que dans les Options
local QUALITY = { { 0, "Tous les objets" }, { 1, "Blancs et mieux" }, { 2, "Verts et mieux" }, { 3, "Bleus et mieux" }, { 4, "Violets et mieux" } }
ns.ConfortDefine("butin", "Butin à l'écran", {
  { key = "lootToast", opt = "lootToast", label = "Objets reçus à l'écran", desc = "Chaque objet que tu reçois s'affiche un instant, avec son prix de revente." },
  { key = "lootFeedQuality", parent = "lootToast", label = "Objets à afficher", desc = "Selon leur qualité.", kind = "choice", options = QUALITY, def = 0, ofa = "lootFeedQuality", both = true, fromOfa = ns.ConfortNearest(QUALITY) },
  { key = "lootFeedMoney", parent = "lootToast", label = "L'or ramassé", desc = "Ce que tu ramasses sur les monstres, pas tes ventes.", def = true, ofa = "lootFeedMoney", both = true },
  { key = "lootFeedSkillWeapon", parent = "lootToast", label = "Progrès avec tes armes", desc = "Chaque point gagné avec une arme ou en défense.", def = true, ofa = "lootFeedSkillWeapon", both = true },
  { key = "lootFeedSkillProf", parent = "lootToast", label = "Progrès de tes métiers", desc = "Chaque point gagné dans un métier.", def = true, ofa = "lootFeedSkillProf", both = true },
  { key = "lootFeedScale", parent = "lootToast", label = "Taille du texte", desc = "Des lignes qui s'affichent.", kind = "choice", options = ns.CONFORT_SIZES, def = 100, ofa = "lootFeedScale", both = true, fromOfa = ns.ConfortNearest(ns.CONFORT_SIZES),
    more = { { key = "lootFeedTest", kind = "action", button = "Essayer", run = function() if ns.TestLootToasts then ns:TestLootToasts() end end } } },
  { key = "lootFeedMove", parent = "lootToast", label = "Place à l'écran", desc = "Glisse le cadre où tu veux, clic droit pour finir.", kind = "action", button = "Déplacer", run = function() if ns.MoveLootToasts then ns:MoveLootToasts() end end,
    more = { { key = "lootFeedReset", kind = "action", button = "Replacer", run = function() if ns.MoveLootToasts then ns:MoveLootToasts(true) end end } } },
  { key = "lootAlert", opt = "lootAlert", label = "Alerte d'amélioration ramassée", desc = "Un message quand tu ramasses un objet qui t'améliore." },
  { key = "lootSound", opt = "lootSound", parent = "lootAlert", label = "Avec un son", desc = "Joué en même temps que l'alerte." },
})

-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Objets reçus à l'écran (option « lootToast ») : chaque objet qui arrive dans tes sacs (butin, achat, récompense
-- de quête, fabrication) s'affiche un instant à droite de ton personnage, avec son prix de revente. Le texte
-- apparaît en fondu, remonte légèrement puis disparaît ; plusieurs objets s'empilent.
-- Source : le message du jeu « Vous recevez le butin : … » (CHAT_MSG_LOOT), pour tes propres objets seulement.

local LIFE, FADE_IN, FADE_OUT = 3.2, 0.25, 0.9 -- durée de vie, apparition, disparition (secondes)
local RISE, ROW, MAX = 34, 22, 6                -- montée (px), hauteur d'une ligne, lignes à l'écran au plus
local X, Y = 70, -30                            -- position de départ : à droite du centre de l'écran (le personnage)
local GREY = "|cff9d9d9d"

-- Début des messages du jeu pour tes propres objets (formats du client, sinon français et anglais).
-- Les objets des autres joueurs (« X reçoit le butin : … ») et les jets de dés ne commencent pas ainsi.
local FORMATS = { "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE",
  "LOOT_ITEM_CREATED_SELF", "LOOT_ITEM_CREATED_SELF_MULTIPLE" }
local FALLBACK = { "Vous recevez le butin : %s.", "Vous recevez l'objet : %s.", "Vous créez : %s.",
  "You receive loot: %s.", "You receive item: %s.", "You create: %s." }
local prefixes
local function selfPrefixes()
  if prefixes then return prefixes end
  prefixes = {}
  local seen = {}
  local function add(fmt)
    local pre = ns.isStr(fmt) and fmt:match("^(.-)%%s")
    if pre and #pre >= 4 and not seen[pre] then seen[pre] = true; prefixes[#prefixes + 1] = pre end
  end
  for _, k in ipairs(FORMATS) do add(rawget(_G, k)) end
  for _, f in ipairs(FALLBACK) do add(f) end
  return prefixes
end

-- Objet reçu dans un message du jeu : id, lien, nombre ; nil si le message ne parle pas d'un objet à toi
local function parse(msg)
  if not ns.isStr(msg) then return nil end -- valeur secrète (combat) : ignorée
  local mine = false
  for _, pre in ipairs(selfPrefixes()) do
    if msg:sub(1, #pre) == pre then mine = true; break end
  end
  if not mine then return nil end
  local id = tonumber(msg:match("|Hitem:(%d+)"))
  if not id then return nil end
  local s, e = msg:find("|Hitem:.-|h.-|h")
  local link = msg:sub(s, e)
  local color = msg:sub(1, s - 1):match("(|c%x%x%x%x%x%x%x%x)$")
  local tail = msg:sub(e + 1)
  local count = tonumber(tail:match("x(%d+)")) or 1
  return id, (color or "") .. link .. (color and "|r" or ""), count, color
end
ns._LootParse = parse -- pour les tests

-- Valeur affichée : prix de revente au marchand ; si l'hôtel des ventes en donne nettement plus, ce prix-là (« HV »)
local function priceText(id, count, link)
  local sell = ns.VendorSellPrice and ns:VendorSellPrice(id)
  local ah = ns.AHValue and ns:AHValue(id, link)
  if ns.isNum(ah) and ah > 0 and (not sell or ah * 0.95 > sell * 1.2) then
    return ns.MoneyShort(ah * count) .. "  " .. GREY .. "HV|r"
  end
  if sell then return ns.MoneyShort(sell * count) end
  return nil
end

local function itemIcon(id)
  local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not get then return nil end
  local ok, _, _, _, _, icon = pcall(get, id)
  return ok and (ns.isNum(icon) or ns.isStr(icon)) and icon or nil
end

local function setFont(fs, size)
  fs:SetFontObject(GameFontHighlightLarge)
  pcall(fs.SetFont, fs, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "OUTLINE")
  fs:SetShadowOffset(1, -1)
end

-- Place choisie par le joueur, en points de l'écran depuis son centre, et taille des lignes
local function spot()
  local p = ns.db and ns.db.lootToastPos
  if p then return p[1], p[2] end
  return X, Y
end
local function scale() return (tonumber(ns:Confort("lootFeedScale")) or 100) / 100 end

local pool, active = {}, {}
local serial = 0 -- numéro de chaque affichage (un cadre repris change de numéro)
local driver

local function newToast()
  local f = table.remove(pool)
  if f then return f end
  f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(360, ROW); f:SetFrameStrata("HIGH"); f:EnableMouse(false)
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(18, 18); f.icon:SetPoint("LEFT")
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- (nom : déjà dans la langue choisie, voir plus bas ; prix : « HV » traduit)
  f.name = f:CreateFontString(nil, "OVERLAY"); setFont(f.name, 15)
  f.name:SetPoint("LEFT", f.icon, "RIGHT", 6, 0); f.name:SetJustifyH("LEFT"); f.name:SetWordWrap(false)
  f.price = ns.TrFS(f:CreateFontString(nil, "OVERLAY")); setFont(f.price, 13)
  f.price:SetPoint("LEFT", f.name, "RIGHT", 10, 0); f.price:SetJustifyH("LEFT")
  f:Hide()
  return f
end

local function release(i)
  local t = table.remove(active, i)
  if t then t:Hide(); pool[#pool + 1] = t end
end

-- Apparition, montée, disparition ; les lignes plus anciennes glissent au-dessus de la nouvelle
local function step(_, elapsed)
  local now = GetTime()
  for i = #active, 1, -1 do
    if now - active[i].born >= LIFE then release(i) end
  end
  local n = #active
  local x, y = spot()
  local s = scale()
  for i, t in ipairs(active) do
    local age = now - t.born
    local a = 1
    if age < FADE_IN then a = age / FADE_IN elseif age > LIFE - FADE_OUT then a = (LIFE - age) / FADE_OUT end
    local p = math.min(1, age / LIFE)
    local target = (n - i) * ROW + RISE * (1 - (1 - p) * (1 - p))
    t.ty = t.ty and (t.ty + (target - t.ty) * math.min(1, (elapsed or 0) * 12)) or target
    t:SetAlpha(math.max(0, math.min(1, a)))
    t:ClearAllPoints(); t:SetPoint("LEFT", UIParent, "CENTER", x / s, y / s + t.ty)
  end
  if n == 0 and driver then driver:Hide() end
end

-- Nouvelle ligne : icône, texte (déjà dans la bonne langue) et, à droite, un prix ou rien
local function push(icon, text, price)
  if #active >= MAX then release(1) end
  local t = newToast()
  t:SetScale(scale())
  t.icon:SetTexture(icon); t.name:SetText(text); t.price:SetText(price or "")
  t.born, t.ty = GetTime(), false -- (false : position pas encore placée)
  serial = serial + 1; t.serial = serial
  t:SetAlpha(0); t:Show()
  active[#active + 1] = t
  if not driver then driver = CreateFrame("Frame"); driver:SetScript("OnUpdate", step) end
  driver:Show()
  step(nil, 0)
  return t
end

-- Qualité d'un objet : le jeu, sinon la couleur de son lien (ancienne « |cff… » ou nouvelle « |cnIQ3: »)
local HEX = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000" }
local function quality(id, link)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, _, _, q = pcall(f or function() end, id)
  if ok and ns.isNum(q) then return q end
  q = tonumber(link:match("|cnIQ(%d)"))
  local c = link:match("|c(%x%x%x%x%x%x%x%x)")
  for i, h in pairs(HEX) do if c and c:lower() == h then q = i end end
  return q
end

function ns:ShowLootToast(id, link, count)
  if not (self:Opt("lootToast") and id) then return end
  local q = quality(id, link)
  if q and q < (tonumber(self:Confort("lootFeedQuality")) or 0) then return end
  -- Nom sans crochets, dans la langue de l'interface (le lien traduit donne le nom anglais si on l'a choisi)
  local shown = ns.Tr and ns.Tr(link) or link
  local name = shown:match("|h%[(.-)%]|h") or shown:match("|h(.-)|h") or "?"
  local color = link:match("^(|c%x%x%x%x%x%x%x%x)") or "|c" .. (HEX[q or 1] or HEX[1])
  local price = priceText(id, count, link)
  local t = push(itemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark",
    color .. "+" .. name .. "|r" .. (count > 1 and (" |cffffffffx" .. count .. "|r") or ""), price)
  -- Objet pas encore connu du jeu (prix inconnu) : nouvel essai un peu plus tard
  if not price and C_Timer then
    local mine = serial
    C_Timer.After(0.6, function()
      -- (cadre repris entre-temps par un autre objet : son prix n'est pas le nôtre)
      if t.serial == mine and t:IsShown() then t.price:SetText(priceText(id, count, link) or "") end
    end)
  end
  return t
end
ns._LootToasts = function() return active end -- pour les tests
ns._LootToastStep = step

---------------------------------------------------------------------------
-- Or ramassé et progrès : mêmes lignes
---------------------------------------------------------------------------
local function wants(key) return ns:Opt("lootToast") and ns:Confort(key) and true or false end
-- La somme vient de la différence dans la bourse, le message du jeu dit seulement que c'est du butin (et pas une
-- vente ou du courrier) : les deux arrivent dans un ordre variable, à un instant près
local COIN = "Interface\\Icons\\INV_Misc_Coin_01"
local purse, gain, looted
local function money(isLoot)
  local t = GetTime()
  if isLoot then looted = t
  else
    local m = GetMoney and GetMoney()
    if not ns.isNum(m) then return end
    if purse and m > purse then gain = { n = m - purse, t = t } end
    purse = m
  end
  if not (gain and looted) then return end
  if math.abs(gain.t - looted) <= 1.5 then
    if wants("lootFeedMoney") then push(COIN, "|cffffffff+|r " .. ns.MoneyText(gain.n)) end
    gain, looted = nil, nil
  end
end

-- « Votre compétence en Épées est passée à 134. » : le format du jeu devient un motif (nom et nombre, dans l'ordre
-- où la langue les met)
local skillPattern, skillOrder
local function skillGain(msg)
  if not ns.isStr(msg) then return end
  if not skillPattern then
    local fmt = rawget(_G, "SKILL_RANK_UP")
    fmt = ns.isStr(fmt) and fmt or "Votre compétence en %s est passée à %d."
    skillOrder = {}
    fmt = fmt:gsub("%%(%d?)%$?([sd])", function(_, k) skillOrder[#skillOrder + 1] = k; return k == "d" and "\1" or "\2" end)
    skillPattern = "^" .. fmt:gsub("%p", "%%%0"):gsub("\1", "(%%d+)"):gsub("\2", "(.+)")
  end
  local a, b = msg:match(skillPattern)
  if not (a and b) then return end
  if skillOrder[1] == "d" then a, b = b, a end
  return a, tonumber(b)
end
ns._SkillGain = skillGain -- pour les tests
local function profession(name)
  if not (GetProfessions and GetProfessionInfo) then return end
  for _, i in pairs({ GetProfessions() }) do
    local n, icon = GetProfessionInfo(i)
    if ns.isStr(n) and n == name then return true, icon end
  end
end
local function skill(msg)
  local name, rank = skillGain(msg)
  if not name then return end
  local prof, icon = profession(name)
  if not wants(prof and "lootFeedSkillProf" or "lootFeedSkillWeapon") then return end
  icon = (ns.isNum(icon) or (ns.isStr(icon) and icon ~= "")) and icon or "Interface\\Icons\\" .. (prof and "INV_Misc_Note_05" or "Ability_MeleeDamage")
  push(icon, "|cff6fa8ff" .. name .. "|r |cffffffff" .. (rank or "") .. "|r")
end

function ns:TestLootToasts()
  if not self:Opt("lootToast") then ns.Notice("Active d'abord les objets reçus à l'écran.") return end
  push("Interface\\Icons\\INV_Misc_Bag_10", "|cff1eff00+" .. ns.Tr("Exemple d'objet") .. "|r", ns.MoneyText(1250))
  if self:Confort("lootFeedMoney") then push(COIN, "|cffffffff+|r " .. ns.MoneyText(342)) end
end

-- Cadre à glisser, à la place des lignes ; reset : retour à la place de départ
local mover
function ns:MoveLootToasts(reset)
  if reset then
    self.db.lootToastPos = nil
    if mover then mover:Hide() end
    ns:TestLootToasts()
    return
  end
  if not mover then
    local T = ns.Theme
    local f = CreateFrame("Button", nil, UIParent)
    f:SetSize(260, 60); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:SetMovable(true)
    f.box = T.box(f, "BACKGROUND", 8); f.box:SetColors(T.skin().bg, T.accent(), 0.8)
    f.text = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")); T.font(f.text, "medium", 12)
    f.text:SetPoint("CENTER"); f.text:SetText("Butin à l'écran · Clic droit pour finir")
    f:RegisterForDrag("LeftButton"); f:RegisterForClicks("RightButtonUp")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(b)
      b:StopMovingOrSizing()
      local left = b:GetLeft()
      local _, cy = b:GetCenter()
      local ux, uy = UIParent:GetCenter()
      if ns.isNum(left) and ns.isNum(cy) and ns.isNum(ux) and ns.isNum(uy) then
        ns.db.lootToastPos = { math.floor(left - ux + 0.5), math.floor(cy - uy + 0.5) }
      end
    end)
    f:SetScript("OnClick", function(b) b:Hide(); ns:TestLootToasts() end)
    f:Hide()
    mover = f
  end
  if mover:IsShown() then mover:Hide() return end
  local x, y = spot()
  mover:ClearAllPoints(); mover:SetPoint("LEFT", UIParent, "CENTER", x, y); mover:Show()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "CHAT_MSG_SKILL", "PLAYER_MONEY", "PLAYER_ENTERING_WORLD" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event, msg)
  -- (la bourse est suivie même option coupée : sinon, le premier gain après l'avoir remise serait faux)
  if event == "PLAYER_MONEY" then pcall(money) return end
  if event == "PLAYER_ENTERING_WORLD" then purse = GetMoney and ns.isNum(GetMoney()) and GetMoney() or nil return end
  if not ns:Opt("lootToast") then return end
  if event == "CHAT_MSG_MONEY" then pcall(money, true)
  elseif event == "CHAT_MSG_SKILL" then pcall(skill, msg)
  else
    local ok, id, link, count = pcall(parse, msg)
    if ok and id then pcall(ns.ShowLootToast, ns, id, link, count) end
  end
end)
end)
