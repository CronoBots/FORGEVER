local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Objets reçus à l'écran (option « lootToast ») : chaque objet qui arrive dans tes sacs (butin, achat, récompense
-- de quête, fabrication) s'affiche un instant à droite de ton personnage, avec son prix de revente. Le texte
-- apparaît en fondu, remonte légèrement puis disparaît ; plusieurs objets s'empilent.
-- Source : le message du jeu « Vous recevez le butin : … » (CHAT_MSG_LOOT), pour tes propres objets seulement.

local LIFE, FADE_IN, FADE_OUT = 3.2, 0.25, 0.9 -- durée de vie, apparition, disparition (secondes)
local RISE, ROW, MAX = 34, 22, 6                -- montée (px), hauteur d'une ligne, lignes à l'écran au plus
local X, Y = 70, -30                            -- position : à droite du centre de l'écran (le personnage)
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
local function priceText(id, count)
  local sell = ns.VendorSellPrice and ns:VendorSellPrice(id)
  local ah = ns.AHPrice and ns:AHPrice(id)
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
  for i, t in ipairs(active) do
    local age = now - t.born
    local a = 1
    if age < FADE_IN then a = age / FADE_IN elseif age > LIFE - FADE_OUT then a = (LIFE - age) / FADE_OUT end
    local p = math.min(1, age / LIFE)
    local target = (n - i) * ROW + RISE * (1 - (1 - p) * (1 - p))
    t.ty = t.ty and (t.ty + (target - t.ty) * math.min(1, (elapsed or 0) * 12)) or target
    t:SetAlpha(math.max(0, math.min(1, a)))
    t:ClearAllPoints(); t:SetPoint("LEFT", UIParent, "CENTER", X, Y + t.ty)
  end
  if n == 0 and driver then driver:Hide() end
end

function ns:ShowLootToast(id, link, count)
  if not (self:Opt("lootToast") and id) then return end
  if #active >= MAX then release(1) end
  local t = newToast()
  -- Nom sans crochets, dans la langue de l'interface (le lien traduit donne le nom anglais si on l'a choisi)
  local shown = ns.Tr and ns.Tr(link) or link
  local name = shown:match("|h%[(.-)%]|h") or shown:match("|h(.-)|h") or "?"
  local color = link:match("^(|c%x%x%x%x%x%x%x%x)") or "|cffffffff"
  t.name:SetText(color .. "+" .. name .. "|r" .. (count > 1 and (" |cffffffffx" .. count .. "|r") or ""))
  t.icon:SetTexture(itemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark")
  local price = priceText(id, count)
  t.price:SetText(price or "")
  t.born, t.ty = GetTime(), false -- (false : position pas encore placée)
  serial = serial + 1; t.serial = serial
  t:SetAlpha(0); t:Show()
  active[#active + 1] = t
  if not driver then driver = CreateFrame("Frame"); driver:SetScript("OnUpdate", step) end
  driver:Show()
  step(nil, 0)
  -- Objet pas encore connu du jeu (prix inconnu) : nouvel essai un peu plus tard
  if not price and C_Timer then
    local mine = serial
    C_Timer.After(0.6, function()
      -- (cadre repris entre-temps par un autre objet : son prix n'est pas le nôtre)
      if t.serial == mine and t:IsShown() then t.price:SetText(priceText(id, count) or "") end
    end)
  end
  return t
end
ns._LootToasts = function() return active end -- pour les tests
ns._LootToastStep = step

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_LOOT")
ev:SetScript("OnEvent", function(_, _, msg)
  if not ns:Opt("lootToast") then return end
  local ok, id, link, count = pcall(parse, msg)
  if ok and id then pcall(ns.ShowLootToast, ns, id, link, count) end
end)
end)
