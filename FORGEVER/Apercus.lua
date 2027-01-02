local ADDON, ns = ...

-- Aperçu au survol d'un réglage (25/12/2026 : « j'aimerais avoir un guide qui affiche un aperçu de chaque option possible
-- avec l'addon » ; choix : « Aperçu au survol »). Sous l'infobulle d'un réglage, un petit cadre montre ce que l'option
-- affiche, dessiné par l'addon avec un exemple : aucune image à télécharger, rien à refaire quand une page change.
-- Un aperçu est une fonction qui rend sa description (lue au survol : la langue est alors connue) :
--   { kind = "tip",   title = nom de l'objet, lines = { ligne… } }           une infobulle d'objet ou de PNJ
--   { kind = "icons", icons = { { icon, tl, tr, bl, br, grey, red, dim, border } … }, caption = texte }   des cases de sac
--   { kind = "msg",   lines = { ligne… } }                                    un message à l'écran
--   { kind = "list",  title = titre, rows = { { icon, text, right } … } }     des lignes avec une icône (petite fenêtre, liste)
--   { kind = "bar",   bars = { { label, value = 0 à 1, color = { r, g, b }, right } … } }   des barres (temps, vie, progression)
--   { kind = "map",   pins = { { x = 0 à 1, y = 0 à 1, color = { r, g, b }, icon, label } … } }   un coin de carte avec ses repères
-- Tous acceptent « caption » : une phrase grise sous l'exemple.
-- Une ligne est un texte, ou { gauche, droite }. Les lignes que l'option AJOUTE portent leurs vraies couleurs ; celles du
-- jeu sont en gris, pour qu'on voie d'un coup d'œil ce qui change.
-- Réglage « settingsPreview » (Réglages › Général) : coupé, seule l'infobulle du réglage reste.

local SPECS = {}
local KINDS = { tip = true, icons = true, msg = true, list = true, bar = true, map = true }
local MAX_BARS, MAX_PINS, MAP_H = 4, 8, 96
local WIDTH, PAD, LINE, ICON = 280, 10, 15, 34
local MAX_LINES, MAX_ICONS = 12, 6

function ns.Preview(key, fn) if type(key) == "string" and type(fn) == "function" then SPECS[key] = fn end end
function ns.PreviewKeys()
  local out = {}
  for k in pairs(SPECS) do out[#out + 1] = k end
  table.sort(out)
  return out
end
-- Description d'un aperçu, vérifiée : nil si le réglage n'en a pas ou si elle est mal faite
function ns.PreviewSpec(key)
  local fn = SPECS[key]
  if not fn then return nil end
  local ok, s = pcall(fn)
  if not (ok and type(s) == "table" and KINDS[s.kind]) then return nil end
  if s.kind == "icons" then
    if type(s.icons) ~= "table" or #s.icons == 0 then return nil end
  elseif s.kind == "list" then
    if type(s.rows) ~= "table" or #s.rows == 0 then return nil end
  elseif s.kind == "bar" then
    if type(s.bars) ~= "table" or #s.bars == 0 then return nil end
    for _, b in ipairs(s.bars) do if type(b) ~= "table" or type(b.value) ~= "number" then return nil end end
  elseif s.kind == "map" then
    if type(s.pins) ~= "table" or #s.pins == 0 then return nil end
    for _, p in ipairs(s.pins) do if type(p) ~= "table" or type(p.x) ~= "number" or type(p.y) ~= "number" then return nil end end
  elseif type(s.lines) ~= "table" or #s.lines == 0 then return nil end
  return s
end
local function on() return not (ns.db and ns.ConfortOn and ns.ConfortRow and ns.ConfortRow("settingsPreview")) or ns:ConfortOn("settingsPreview") end

---------------------------------------------------------------------------
-- Le cadre : l'allure d'une infobulle du jeu, posé sous celle du réglage
---------------------------------------------------------------------------
local frame
local function build()
  if frame then return frame end
  local f = CreateFrame("Frame", "FORGEVERApercu", UIParent, "TooltipBackdropTemplate")
  f:SetFrameStrata("TOOLTIP"); f:SetWidth(WIDTH); f:Hide()
  if f.SetClampedToScreen then f:SetClampedToScreen(true) end
  f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.head:SetPoint("TOPLEFT", PAD, -8)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
  f.caption = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.caption:SetJustifyH("LEFT"); f.caption:SetWordWrap(true); f.caption:SetWidth(WIDTH - 2 * PAD)
  f.left, f.right, f.rowIcon, f.icons = {}, {}, {}, {}
  for i = 1, MAX_LINES do
    local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); l:SetJustifyH("LEFT"); l:SetWordWrap(false)
    local r = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r:SetJustifyH("RIGHT"); r:SetWordWrap(false)
    local t = f:CreateTexture(nil, "ARTWORK"); t:SetSize(LINE - 2, LINE - 2); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.left[i], f.right[i], f.rowIcon[i] = l, r, t
  end
  for i = 1, MAX_ICONS do
    local b = CreateFrame("Frame", nil, f); b:SetSize(ICON, ICON)
    b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.shade = b:CreateTexture(nil, "OVERLAY"); b.shade:SetAllPoints(); b.shade:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.edge = {}
    for k = 1, 4 do
      local e = b:CreateTexture(nil, "OVERLAY"); e:SetTexture("Interface\\Buttons\\WHITE8X8"); b.edge[k] = e
    end
    b.edge[1]:SetPoint("TOPLEFT", -1, 1); b.edge[1]:SetPoint("TOPRIGHT", 1, 1); b.edge[1]:SetHeight(2)
    b.edge[2]:SetPoint("BOTTOMLEFT", -1, -1); b.edge[2]:SetPoint("BOTTOMRIGHT", 1, -1); b.edge[2]:SetHeight(2)
    b.edge[3]:SetPoint("TOPLEFT", -1, 1); b.edge[3]:SetPoint("BOTTOMLEFT", -1, -1); b.edge[3]:SetWidth(2)
    b.edge[4]:SetPoint("TOPRIGHT", 1, 1); b.edge[4]:SetPoint("BOTTOMRIGHT", 1, -1); b.edge[4]:SetWidth(2)
    b.corner = {}
    for k, at in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
      local c = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
      c:SetPoint(at, (k % 2 == 1) and 1 or -1, (k <= 2) and -1 or 1)
      b.corner[k] = c
    end
    f.icons[i] = b
  end
  f.bars = {}
  for i = 1, MAX_BARS do
    local b = CreateFrame("Frame", nil, f); b:SetSize(WIDTH - 2 * PAD, 16)
    b.back = b:CreateTexture(nil, "BACKGROUND"); b.back:SetAllPoints(); b.back:SetTexture("Interface\\Buttons\\WHITE8X8"); b.back:SetVertexColor(0, 0, 0, 0.55)
    b.fill = b:CreateTexture(nil, "ARTWORK"); b.fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    b.fill:SetPoint("TOPLEFT"); b.fill:SetPoint("BOTTOMLEFT")
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.label:SetPoint("LEFT", 4, 0); b.label:SetJustifyH("LEFT"); b.label:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.right:SetPoint("RIGHT", -4, 0); b.right:SetJustifyH("RIGHT")
    f.bars[i] = b
  end
  -- Un coin de carte : un fond de parchemin sombre, des repères ronds ou en icône, leur nom à côté
  local m = CreateFrame("Frame", nil, f); m:SetSize(WIDTH - 2 * PAD, MAP_H)
  m.back = m:CreateTexture(nil, "BACKGROUND"); m.back:SetAllPoints(); m.back:SetTexture("Interface\\Buttons\\WHITE8X8"); m.back:SetVertexColor(0.16, 0.13, 0.09, 0.95)
  m.pins = {}
  for i = 1, MAX_PINS do
    local p = CreateFrame("Frame", nil, m); p:SetSize(12, 12)
    p.tex = p:CreateTexture(nil, "ARTWORK"); p.tex:SetAllPoints()
    p.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); p.label:SetWordWrap(false)
    m.pins[i] = p
  end
  f.map = m
  frame = f
  return f
end

local function hideAll(f)
  f.title:Hide(); f.caption:Hide()
  for i = 1, MAX_LINES do f.left[i]:Hide(); f.right[i]:Hide(); f.rowIcon[i]:Hide() end
  for i = 1, MAX_ICONS do f.icons[i]:Hide() end
  for i = 1, MAX_BARS do f.bars[i]:Hide() end
  f.map:Hide()
end
local function putBars(f, bars, y)
  local w = WIDTH - 2 * PAD
  for i = 1, math.min(#bars, MAX_BARS) do
    local d, b = bars[i], f.bars[i]
    local c = type(d.color) == "table" and d.color or { 0.2, 0.7, 0.25 }
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", PAD, y)
    b.fill:SetWidth(math.max(1, w * math.max(0, math.min(1, d.value))))
    b.fill:SetVertexColor(c[1] or 1, c[2] or 1, c[3] or 1, 1)
    b.label:SetText(tostring(d.label or "")); b.right:SetText(tostring(d.right or ""))
    b:Show()
    y = y - 20
  end
  return y
end
local function putMap(f, pins, y)
  local m, w = f.map, WIDTH - 2 * PAD
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", PAD, y); m:Show()
  for i = 1, MAX_PINS do
    local d, p = pins[i], m.pins[i]
    if d then
      local x, py = math.max(0, math.min(1, d.x)), math.max(0, math.min(1, d.y))
      p:ClearAllPoints(); p:SetPoint("CENTER", m, "TOPLEFT", 8 + x * (w - 16), -(8 + py * (MAP_H - 16)))
      local c = type(d.color) == "table" and d.color or { 1, 0.82, 0 }
      if d.icon then
        p.tex:SetTexture(d.icon); p.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92); p.tex:SetVertexColor(1, 1, 1)
      else
        p.tex:SetTexture("Interface\\COMMON\\Indicator-Gray"); p.tex:SetTexCoord(0, 1, 0, 1); p.tex:SetVertexColor(c[1] or 1, c[2] or 1, c[3] or 1)
      end
      p.label:ClearAllPoints()
      if x > 0.6 then p.label:SetPoint("RIGHT", p, "LEFT", -2, 0) else p.label:SetPoint("LEFT", p, "RIGHT", 2, 0) end
      p.label:SetText(tostring(d.label or "")); p:Show()
    else p:Hide() end
  end
  return y - MAP_H - 6
end
-- Lignes de texte à partir de y ; rend le y suivant et le nombre de lignes posées
local function putLines(f, lines, y, big)
  local n = 0
  for i = 1, math.min(#lines, MAX_LINES) do
    local v = lines[i]
    local l, r = f.left[i], f.right[i]
    l:ClearAllPoints(); r:ClearAllPoints()
    l:SetFontObject(big and "GameFontNormalLarge" or "GameFontHighlightSmall")
    local icon = type(v) == "table" and v.icon or nil
    local left = type(v) == "table" and (v.text or v[1]) or v
    local right = type(v) == "table" and (v.right or v[2]) or nil
    local x = PAD
    if icon then
      local t = f.rowIcon[i]
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", PAD, y); t:SetTexture(icon); t:Show()
      x = PAD + LINE + 3
    end
    if big then
      l:SetPoint("TOP", f, "TOP", 0, y); l:SetJustifyH("CENTER"); l:SetWidth(WIDTH - 2 * PAD)
    else
      -- (la droite prend la place de son texte, comme une ligne à deux colonnes du jeu ; la gauche a le reste)
      local rw = 0
      if right then
        r:SetPoint("TOPRIGHT", -PAD, y); r:SetWidth(0); r:SetText(tostring(right)); r:Show()
        local okW, sw = pcall(function() return r:GetStringWidth() end)
        rw = math.min(okW and tonumber(sw) or 70, WIDTH - x - PAD - 40) + 6
      end
      l:SetPoint("TOPLEFT", x, y); l:SetJustifyH("LEFT"); l:SetWidth(WIDTH - x - PAD - rw)
    end
    l:SetText(tostring(left or "")); l:Show()
    y = y - (big and LINE + 6 or LINE)
    n = n + 1
  end
  return y, n
end
local EDGE_HIDE = { 0, 0, 0, 0 }
local function putIcons(f, icons, y)
  local n = math.min(#icons, MAX_ICONS)
  for i = 1, n do
    local d, b = icons[i], f.icons[i]
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", PAD + (i - 1) * (ICON + 8), y)
    b.tex:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    if b.tex.SetDesaturated then b.tex:SetDesaturated(d.grey and true or false) end
    if d.red then b.tex:SetVertexColor(1, 0.25, 0.25) else b.tex:SetVertexColor(1, 1, 1) end
    b.shade:SetVertexColor(0, 0, 0, d.dim and 0.65 or 0)
    local e = d.border or EDGE_HIDE
    for k = 1, 4 do b.edge[k]:SetVertexColor(e[1], e[2], e[3], d.border and 1 or 0) end
    b.corner[1]:SetText(d.tl or ""); b.corner[2]:SetText(d.tr or ""); b.corner[3]:SetText(d.bl or ""); b.corner[4]:SetText(d.br or "")
    b:Show()
  end
  return y - ICON - 6
end

-- Dessine l'aperçu d'un réglage sous « anchor » (l'infobulle du réglage). Rend true s'il est montré.
function ns.ShowPreview(key, anchor)
  if not on() then if frame then frame:Hide() end return false end
  local s = ns.PreviewSpec(key)
  if not s then if frame then frame:Hide() end return false end
  local f = build()
  hideAll(f)
  f.head:SetText("|cffffd100" .. ns.FrEn("Aperçu", "Preview") .. "|r")
  local y = -8 - LINE - 2
  if s.kind == "tip" then
    if s.title then
      f.title:ClearAllPoints(); f.title:SetPoint("TOPLEFT", PAD, y); f.title:SetWidth(WIDTH - 2 * PAD)
      f.title:SetText(s.title); f.title:Show()
      y = y - LINE - 3
    end
    y = putLines(f, s.lines, y)
  elseif s.kind == "msg" then
    y = putLines(f, s.lines, y - 4, true)
  elseif s.kind == "list" then
    if s.title then
      f.title:ClearAllPoints(); f.title:SetPoint("TOPLEFT", PAD, y); f.title:SetWidth(WIDTH - 2 * PAD)
      f.title:SetText(s.title); f.title:Show()
      y = y - LINE - 3
    end
    y = putLines(f, s.rows, y)
  elseif s.kind == "bar" then
    y = putBars(f, s.bars, y - 2)
  elseif s.kind == "map" then
    y = putMap(f, s.pins, y - 2)
  else
    y = putIcons(f, s.icons, y - 2)
  end
  if s.caption then
    f.caption:ClearAllPoints(); f.caption:SetPoint("TOPLEFT", PAD, y - 2)
    f.caption:SetText("|cff9a9a9a" .. s.caption .. "|r"); f.caption:Show()
    local h = f.caption.GetStringHeight and f.caption:GetStringHeight() or LINE
    y = y - 2 - math.max(LINE, tonumber(h) or LINE)
  end
  f:SetHeight(-y + 8)
  f:ClearAllPoints()
  if anchor then f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
  f.key = key
  f:Show()
  return true
end
function ns.HidePreview() if frame then frame.key = nil; frame:Hide() end end
function ns._PreviewFrame() return frame end -- (tests)

if ns.ConfortDefine then
  ns.ConfortDefine("general", "Découvrir FORGEVER", {
    { key = "settingsPreview", def = true, label = "Aperçu des réglages au survol",
      desc = "Sous l'infobulle d'un réglage, un petit cadre montre ce qu'il affiche dans le jeu, avec un exemple." },
  })
end

---------------------------------------------------------------------------
-- Les aperçus. G : une ligne du jeu (grise) ; les lignes de l'addon ont leurs couleurs.
---------------------------------------------------------------------------
local L = function(fr, en) return ns.FrEn(fr, en) end
local function G(t) return "|cff808080" .. t .. "|r" end
local function green(t) return "|cff40ff40" .. t .. "|r" end
local function red(t) return "|cffff4040" .. t .. "|r" end
local function gold(t) return "|cffffd100" .. t .. "|r" end
local function blue(t) return "|cff3fc7eb" .. t .. "|r" end
local function soft(t) return "|cff9a9a9a" .. t .. "|r" end
local HEAD = ns.TIP_BRAND or "|cff33ccffFORGEVER|r" -- (l'en-tête que l'addon met au-dessus de ses lignes, sous un objet)
local RARE, EPIC, UNCO, WHITE_Q = "|cff0070dd", "|cffa335ee", "|cff1eff00", "|cffffffff"
local COIN_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local COIN_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local I = "Interface\\Icons\\"
local function helm() return RARE .. L("Heaume de tyrannie", "Crown of Tyranny") .. "|r" end
local function gameHelm() return G(L("Tête · Mailles", "Head · Mail")), G(L("+25 Endurance", "+25 Stamina")) end
local P = ns.Preview

-- Infobulles d'objet
P("tooltip", function()
  local a, b = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, b, HEAD,
    { WHITE_Q .. L("Précision", "Marksmanship") .. "|r|cff9d9d9d  55.2|r", "|cff0070dd13e|r|cff9d9d9d / 131|r  |cff00ff00" .. L("+16.4 (+42 %)", "+16.4 (+42%)") .. "|r" },
    { L("Meilleur : ", "Best: ") .. EPIC .. L("[Coiffe de belluaire]", "[Beastmaster's Cap]") .. "|r", "|cff9d9d9d71.6|r" },
    "|cff9d9d9d" .. L("Donjon : Balnazzar (Stratholme) · 17 % de chance", "Dungeon: Balnazzar (Stratholme) · 17% chance") .. "|r" } }
end)
P("tooltipBis", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD, " ",
    { gold(L("BiS · Pré-raid", "BiS · Pre-raid")), "|cff9d9d9d5 sources|r" },
    { "|cffabd473" .. L("Chasseur · Précision", "Hunter · Marksmanship") .. "|r", EPIC .. L("2e BiS", "2nd BiS") .. "|r" },
    { "|cfff58cba" .. L("Paladin · Vindicte", "Paladin · Retribution") .. "|r", UNCO .. L("4e BiS", "4th BiS") .. "|r" } } }
end)
P("itemCounts", function()
  return { kind = "tip", title = WHITE_Q .. L("Etoffe runique", "Runecloth") .. "|r", lines = {
    G(L("Composant d'artisanat", "Crafting reagent")), HEAD,
    { L("Possédé (245)", "Owned (245)"), "|cffabd473Drakotan|r |cff9d9d9d" .. L("40 sacs", "40 bags") .. "|r  ·  |cfff58cbaJin'sora|r |cff9d9d9d" .. L("5 HV", "5 AH") .. "|r" },
    { " ", "|cff40c0ff" .. L("Banque de guilde", "Guild Bank") .. "|r |cff9d9d9d200|r" } } }
end)
P("npcLoot", function()
  return { kind = "tip", title = WHITE_Q .. "Balnazzar|r", lines = { G(L("Niveau 62 · Démon (Élite)", "Level 62 · Demon (Elite)")),
    "|cff33ccff" .. L("Butin utile pour toi :", "Loot useful to you:") .. "|r",
    "  " .. RARE .. L("[Heaume de tyrannie]", "[Crown of Tyranny]") .. "|r  |cff00ff00" .. L("+16.4 (+42 %)", "+16.4 (+42%)") .. "|r  |cffb0b0b0" .. L("17 %", "17%") .. "|r",
    "  " .. RARE .. L("[Fléau démoniaque]", "[Demonshear]") .. "|r  |cff00ff00" .. L("+9.1 (+20 %)", "+9.1 (+20%)") .. "|r  |cffb0b0b0" .. L("18 %", "18%") .. "|r" } }
end)
P("useQuest", function()
  return { kind = "tip", title = WHITE_Q .. L("Étoffe de laine", "Wool Cloth") .. "|r", lines = { G(L("Composant d'artisanat", "Crafting reagent")),
    HEAD,
    { gold(L("Pour ta quête", "For your quest")), "|cff40ff40" .. L("Un don de laine", "A Donation of Wool") .. "|r" } } }
end)
P("useProf", function()
  return { kind = "tip", title = WHITE_Q .. L("Etoffe runique", "Runecloth") .. "|r", lines = { G(L("Composant d'artisanat", "Crafting reagent")),
    HEAD,
    { gold(L("Sert en", "Used in")), "|cff40ff40" .. L("Couture", "Tailoring") .. "|r, |cffffffff" .. L("Secourisme", "First Aid") .. " (Jin'sora)|r" } } }
end)
P("useCap", function()
  return { kind = "tip", title = WHITE_Q .. L("Chair de raptor", "Raptor Flesh") .. "|r", lines = { HEAD,
    { gold(L("Pour ta quête", "For your quest")), "|cff40ff40" .. L("Festin de raptor", "Raptor Feast") .. "|r" },
    { gold(L("Sert en", "Used in")), "|cff40ff40" .. L("Cuisine", "Cooking") .. "|r" },
    { gold(L("Familier", "Pet")), "|cff40ff40" .. L("Ton familier le mange", "Your pet eats it") .. "|r" },
    "|cff9a9a9a" .. L("Maj : 1 de plus", "Shift: 1 more") .. "|r" } }
end)
P("useNone", function()
  return { kind = "tip", title = WHITE_Q .. L("Croc de gorille ébréché", "Chipped Gorilla Tooth") .. "|r", lines = {
    G(L("Prix de vente : 4", "Sell price: 4") .. COIN_S), HEAD, soft(L("Aucun usage trouvé pour toi", "No use found for you")) } }
end)
P("useAlt", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, G(L("Lié quand équipé", "Binds when equipped")), HEAD,
    { gold(L("Améliore aussi", "Also upgrades")), "|cfff58cbaJin'sora|r |cff1eff00+3.4|r" } } }
end)
P("useClass", function()
  return { kind = "tip", title = WHITE_Q .. L("Poudre des arcanes", "Arcane Powder") .. "|r", lines = { G(L("Composant", "Reagent")),
    HEAD,
    { gold(L("Composant de", "Reagent for")), "|cff40ff40" .. L("tes sorts", "your spells") .. "|r" } } }
end)
P("useTool", function()
  return { kind = "tip", title = WHITE_Q .. L("Marteau de forgeron", "Blacksmith Hammer") .. "|r", lines = { G(L("Outil", "Tool")),
    HEAD,
    { gold(L("Outil de", "Tool for")), "|cff40ff40" .. L("Forge (212)", "Blacksmithing (212)") .. "|r, |cff9a9a9a" .. L("Ingénierie (48)", "Engineering (48)") .. "|r" } } }
end)
P("useSpecial", function()
  return { kind = "tip", title = WHITE_Q .. L("Coffret en thorium", "Thorium Lockbox") .. "|r", lines = { G(L("Verrouillé", "Locked")),
    HEAD,
    { gold(L("Coffret verrouillé", "Locked box")), "|cffff5555" .. L("Crochetage 225 (tu as 185)", "Lockpicking 225 (you have 185)") .. "|r" } } }
end)
P("useFood", function()
  return { kind = "tip", title = WHITE_Q .. L("Miche de pain", "Homemade Bread") .. "|r", lines = {
    G(L("Utiliser : Rend 2148 points de vie en 30 s", "Use: Restores 2148 health over 30 sec")), HEAD,
    { gold(L("Te rend", "Gives you back")), "|cffffff0046 %|r " .. L("de ta vie", "of your health") } } }
end)
P("usePet", function()
  return { kind = "tip", title = WHITE_Q .. L("Viande rôtie", "Roasted Meat") .. "|r", lines = { G(L("Nourriture", "Food")),
    HEAD,
    { gold(L("Familier", "Pet")), "|cff40ff40" .. L("Ton familier le mange", "Your pet eats it") .. "|r" } } }
end)
P("shortStats", function()
  return { kind = "tip", title = helm(), lines = {
    G(L("Équipé : Augmente de 1 % vos chances de toucher", "Equip: Improves your chance to hit by 1%")),
    soft(L("devient", "becomes")), green(L("+1 % Toucher", "+1% Hit")) } }
end)
P("tipItemLevel", function()
  local a, b = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, b, HEAD, { gold(L("Niveau d'objet", "Item level")), "63" } } }
end)
P("deValue", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD,
    { L("Désenchantement", "Disenchanting"), L("environ ", "about ") .. "3" .. COIN_G .. " 40" .. COIN_S } } }
end)
P("tipOnePrice", function()
  return { kind = "tip", title = "|cff1eff00" .. L("Pierre de gardien", "Guardian Stone") .. "|r", lines = {
    "|cff66bbff" .. L("Composant d'artisanat", "Crafting Reagent") .. "|r", HEAD,
    { gold(L("Marchand", "Vendor")), "1" .. COIN_G .. soft(" ×13 : ") .. "13" .. COIN_G },
    { gold(L("Hôtel des ventes", "Auction house")) .. soft(ns.LANG == "en" and not ns.LANG2 and " · 12/31" or " · 31/12"), green("4" .. COIN_G .. " 30" .. COIN_S) .. soft(" ×13 : ") .. green("55" .. COIN_G .. " 94" .. COIN_S) } },
    caption = L("Le prix du jeu n'est plus répété au-dessus.", "The game's price is no longer repeated above.") }
end)
P("tipPrices", function()
  return { kind = "tip", title = "|cff1eff00" .. L("Pierre de gardien", "Guardian Stone") .. "|r", lines = { HEAD,
    { gold(L("Marchand", "Vendor")), "1" .. COIN_G .. soft(" ×13 : ") .. "13" .. COIN_G },
    { gold(L("Hôtel des ventes", "Auction house")), green("4" .. COIN_G .. " 30" .. COIN_S) .. soft(" ×13 : ") .. green("55" .. COIN_G .. " 90" .. COIN_S) } } }
end)
P("tipCraft", function()
  return { kind = "tip", title = UNCO .. L("Sac en étoffe runique", "Runecloth Bag") .. "|r", lines = { HEAD,
    { gold(L("Coût de fabrication", "Crafting cost")), "3" .. COIN_G .. " 20" .. COIN_S },
    { gold(L("Bénéfice à l'HV", "Auction house profit")), green("+1" .. COIN_G .. " 45" .. COIN_S) } } }
end)
P("wishTip", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD, gold(L("★ Dans ta liste de souhaits", "★ On your wishlist")) } }
end)
P("wishAlert", function()
  return { kind = "msg", lines = { gold(L("Liste de souhaits", "Wishlist")), L("tu as obtenu", "you got"), helm() } }
end)
P("markSigns", function()
  return { kind = "tip", title = WHITE_Q .. L("Poudre des arcanes", "Arcane Powder") .. "|r", lines = { HEAD, "|cff73d980" .. L("Marqué : à garder", "Marked: keep") .. "|r" },
    caption = L("Sur son icône : un cadenas. Une pièce s'il est à vendre.", "On its icon: a padlock. A coin if it is to be sold.") }
end)
P("bossShare", function()
  return { kind = "list", title = L("Tu arrives en route", "You join halfway"), rows = {
    { icon = I .. "INV_Misc_Bone_HumanSkull_01", text = L("Premier boss", "First boss"), right = green(L("vaincu", "defeated")) },
    { icon = I .. "INV_Misc_Bone_HumanSkull_01", text = L("Deuxième boss", "Second boss"), right = soft(L("à faire", "to do")) } },
    caption = L("Dit par un membre du groupe qui a l'addon.", "Told by a group member who has the addon.") }
end)
P("accessShare", function()
  return { kind = "list", title = L("Mon groupe", "My group"), rows = {
    { icon = I .. "INV_Misc_Key_03", text = L("Toi", "You"), right = green(L("accès fait", "access done")) },
    { icon = I .. "INV_Misc_Key_03", text = L("Un membre du groupe", "A group member"), right = gold("5 / 14") } },
    caption = L("Demandé seulement quand tu ouvres la page.", "Asked only when you open the page.") }
end)
P("instanceLimit", function()
  return { kind = "msg", lines = { L("Stratholme : 5 entrées en une heure,", "Stratholme: 5 entries in an hour,"), L("le maximum permis par le jeu.", "the most the game allows."),
    L("La suivante sera possible à 21:40.", "The next one will be possible at 21:40.") } }
end)
P("petSound", function()
  return { kind = "list", rows = { { icon = I .. "Ability_Hunter_BeastCall", text = L("Une bête rare est près de toi", "A rare beast is near you"), right = soft(L("un son", "a sound")) } } }
end)
P("bgWeekly", function()
  return { kind = "msg", lines = { L("Quête de la semaine", "Weekly quest"), L("prête à rendre", "ready to turn in") } }
end)
P("bagsLowOnly", function()
  return { kind = "list", title = L("Proposé", "Suggested"), rows = {
    { icon = I .. "INV_Misc_Bone_02", text = G(L("Objet gris", "Grey item")), right = "12" .. COIN_S },
    { icon = I .. "INV_Fabric_Linen_01", text = L("Objet blanc", "White item"), right = "40" .. COIN_S } },
    caption = L("Coupé : aussi les objets verts et bleus.", "Off: green and blue items too.") }
end)
P("bagsAH", function()
  return { kind = "list", rows = { { icon = I .. "INV_Fabric_Linen_01", text = L("Étoffe runique", "Runecloth"), right = green("2" .. COIN_G .. " " .. L("à l'HV", "at the AH")) } },
    caption = L("Gardé : il vaut plus que son prix au marchand.", "Kept: it is worth more than its vendor price.") }
end)
P("bagsUse", function()
  return { kind = "list", rows = { { icon = I .. "INV_Scroll_03", text = L("Recette que tu peux apprendre", "Recipe you can learn"), right = green(L("Apprendre", "Learn")) } },
    caption = L("Un clic, et la case est libre.", "One click, and the slot is free.") }
end)
P("roomAsk", function()
  return { kind = "list", rows = { { text = L("Vendre ces 8 objets", "Sell these 8 items") }, { text = gold(L("Sûr ? Clique encore", "Sure? Click again")) } } }
end)
P("sellWhere", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD,
    { L("Où le vendre", "Where to sell it"), green(L("Hôtel des ventes, ", "Auction house, ") .. "14" .. COIN_G) } } }
end)
P("deMats", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD, L("Désenchantement", "Disenchanting"),
    { "|cffbfbfbf  " .. L("Grand éclat brillant", "Large Brilliant Shard") .. " ×1|r", "|cffbfbfbf" .. L("99,5 %", "99.5%") .. "|r" },
    { "|cffbfbfbf  " .. L("Cristal de nexus", "Nexus Crystal") .. " ×1|r", "|cffbfbfbf" .. L("0,5 %", "0.5%") .. "|r" },
    "|cff8c8c8c  " .. L("Chances de WoW Classic", "WoW Classic chances") .. "|r" } }
end)
P("recipeTip", function()
  return { kind = "tip", title = UNCO .. L("Patron : sac en étoffe runique", "Pattern: Runecloth Bag") .. "|r", lines = { G(L("Couture (260)", "Tailoring (260)")),
    HEAD,
    { L("Recette connue par", "Recipe known by"), green(L("toi", "you")) },
    { L("Peut l'apprendre", "Can learn it"), green("Jin'sora") },
    { L("Dans la guilde", "In the guild"), "|cff40c0ffBrennos, Kern|r" } } }
end)
P("bossDrops", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD,
    "|cff9d9d9d" .. L("Donjon : Balnazzar (Stratholme) · 17 % de chance", "Dungeon: Balnazzar (Stratholme) · 17% chance") .. "|r" } }
end)
P("questLeftTip", function()
  return { kind = "tip", title = WHITE_Q .. L("Clé du coffre de Jordan", "Jordan's Chest Key") .. "|r", lines = { G(L("Objet de quête", "Quest item")),
    HEAD, "|cff9e9e9e" .. L("Quête finie : tu peux le supprimer", "Quest done: you can throw it away") .. "|r" } }
end)
P("ownBetter", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD,
    "|cffff8080" .. L("Tu possèdes mieux :", "You own better:") .. "|r " .. EPIC .. L("[Heaume de Narv]", "[Helm of Narv]") .. "|r " .. soft(L("· banque", "· bank")) } }
end)
P("nodeSkillTip", function()
  return { kind = "tip", title = WHITE_Q .. L("Riche filon de thorium", "Rich Thorium Vein") .. "|r", lines = {
    { green(L("Minage 275", "Mining 275")), L("la tienne : 290", "yours: 290") } } }
end)
P("unitTarget", function()
  return { kind = "tip", title = "|cffc79c6e" .. "Brennos" .. "|r", lines = { G(L("Guerrier Tauren de niveau 60", "Level 60 Tauren Warrior")),
    { gold(L("Cible", "Target")), "Balnazzar" } } }
end)
P("mailIconSales", function()
  return { kind = "tip", title = "|cffffffff" .. L("Courrier de :", "Mail from:") .. "|r", lines = { G(L("Hôtel des ventes", "Auction House")), " ",
    gold(L("Ventes en route", "Sales on their way")),
    { L("Ichor de non-mort", "Ichor of Undeath"), ns.MoneyText(611) .. "  " .. soft("22 min") },
    { L("Houx préservé ×10", "Preserved Holly ×10"), ns.MoneyText(913) .. "  " .. soft("40 min") },
    { gold("Total"), ns.MoneyText(1524) } } }
end)
P("tomeTip", function()
  return { kind = "tip", title = UNCO .. L("Grimoire de Tourment (rang 4)", "Grimoire of Torment (Rank 4)") .. "|r", lines = { HEAD,
    { gold(L("Marcheur du Vide", "Voidwalker")) .. " · " .. L("Tourment", "Torment"), green(L("déjà appris", "already learned")) } } }
end)
P("noteTip", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, HEAD,
    gold("Note :") .. " " .. WHITE_Q .. L("à garder pour le PvP", "keep for PvP") .. "|r",
    gold(L("Liste :", "List :")) .. " " .. WHITE_Q .. L("Souhaits", "Wishes") .. "|r" } }
end)
P("crateTip", function()
  return { kind = "tip", title = WHITE_Q .. L("Caisse : lingots d'apprenti", "Crate: Apprentice Ingots") .. "|r", lines = { HEAD,
    { gold(L("Faveurs marchandes", "Merchant's Favors")), "+10" },
    { gold(L("Le moins cher", "Cheapest")) .. " 20 × " .. L("Barre de cuivre", "Copper Bar"), "1" .. COIN_G .. " 20" .. COIN_S },
    { soft(L("ou", "or")) .. " 20 × " .. L("Barre d'étain", "Tin Bar"), "2" .. COIN_G .. " 40" .. COIN_S },
    { soft(L("ou", "or")) .. " 10 × " .. L("Barre de bronze", "Bronze Bar"), "3" .. COIN_G } } }
end)
P("hideAppearance", function()
  local a, b = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, b },
    caption = L("La ligne du jeu sur l'apparence non collectée disparaît de l'infobulle.", "The game's line about the uncollected appearance is removed from the tooltip.") }
end)

-- Cases des sacs
P("bagIlvl", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", bl = "63" }, { icon = I .. "INV_Sword_39", bl = "71" }, { icon = I .. "INV_Fabric_Linen_01" } },
    caption = L("Le niveau de l'objet, en bas à gauche des armes et des armures.", "The item level, at the bottom left of weapons and armour.") }
end)
P("bagGreyJunk", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_MonsterClaw_04", grey = true }, { icon = I .. "INV_Misc_Pelt_Wolf_01", grey = true }, { icon = I .. "INV_Potion_54" } },
    caption = L("Ce qui part chez le marchand se voit tout de suite.", "What goes to the vendor stands out at once.") }
end)
P("bagUnusable", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Chest_Plate16", red = true }, { icon = I .. "INV_Scroll_03", red = true }, { icon = I .. "INV_Helmet_03" } },
    caption = L("En rouge : pas pour ta classe, ton niveau, ou recette déjà connue.", "In red: not for your class or level, or a recipe you know.") }
end)
P("bagFade", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_MonsterClaw_04" }, { icon = I .. "INV_Misc_Key_03", dim = true }, { icon = I .. "INV_Misc_Rune_01", dim = true } },
    caption = L("Chez un marchand : ce qui ne se vend pas s'assombrit.", "At a vendor: what cannot be sold goes dark.") }
end)
P("bagSetMark", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", border = { 0.3, 0.7, 1 } }, { icon = I .. "INV_Sword_39", border = { 0.3, 0.7, 1 } }, { icon = I .. "INV_Potion_54" } },
    caption = L("Cadre bleu : la pièce fait partie d'un de tes ensembles.", "Blue frame: the piece belongs to one of your sets.") }
end)
P("bagBoE", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", tr = "|cff8cd9ff" .. L("LqE", "BoE") .. "|r" }, { icon = I .. "INV_Sword_39" } },
    caption = L("Pas encore lié : il peut se vendre ou s'échanger.", "Not bound yet: it can still be sold or traded.") }
end)
P("bagPurpose", function()
  return { kind = "icons", icons = {
      { icon = I .. "INV_Misc_MonsterClaw_04", bl = "|TInterface\\GossipFrame\\AvailableQuestIcon:13:13|t" },
      { icon = I .. "INV_Fabric_Linen_01", bl = "|T" .. I .. "Trade_Tailoring:13:13|t" },
      { icon = I .. "INV_Crate_01", bl = "|TInterface\\Buttons\\UI-GroupLoot-Coin-Up:13:13|t" },
      { icon = I .. "INV_Misc_Pelt_Wolf_01", bl = "|TInterface\\Buttons\\UI-GroupLoot-Pass-Up:13:13|t" } },
    caption = L("En bas à gauche : une quête, ton métier, à ouvrir, aucun usage trouvé.", "Bottom left: a quest, your profession, to open, no use found.") }
end)
P("bagsFull", function()
  return { kind = "list", title = L("Tes sacs sont pleins", "Your bags are full"), rows = {
    { icon = I .. "INV_Misc_MonsterClaw_04", text = "|cff9d9d9d" .. L("Croc de gorille ébréché", "Chipped Gorilla Tooth") .. "|r  " .. soft("4" .. COIN_S .. " · ") .. gold(L("objet gris", "grey item")), right = L("Jeter", "Throw away") },
    { icon = I .. "INV_Misc_Pelt_Wolf_01", text = "|cff9d9d9d" .. L("Touffe de fourrure fine", "Patch of Fine Fur") .. " x3|r  " .. soft("15" .. COIN_S .. " · ") .. gold(L("objet gris", "grey item")), right = L("Jeter", "Throw away") },
    { icon = I .. "INV_Potion_54", text = WHITE_Q .. L("Potion de soins mineure", "Minor Healing Potion") .. "|r  " .. soft("30" .. COIN_S), right = L("Jeter", "Throw away") } },
    caption = L("Ce qui part en premier, puis ce qui vaut le moins.", "What goes first, then what is worth least.") }
end)
P("quiverAmmo", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Quiver_09", br = "3200" } },
    caption = L("Toutes tes flèches, pas seulement celles du carquois.", "All your arrows, not only the quiver's.") }
end)

-- Butin
P("lootAlert", function()
  return { kind = "msg", lines = { "|cff00ff00" .. L("Amélioration ramassée", "Upgrade looted") .. "|r" .. WHITE_Q .. L(" :", ":") .. "|r",
    RARE .. L("[Heaume de tyrannie]", "[Crown of Tyranny]") .. "|r", WHITE_Q .. L("+16.4 (+42 %)", "+16.4 (+42%)") .. "|r" },
    caption = L("En haut de l'écran, quelques secondes.", "At the top of the screen, for a few seconds.") }
end)
P("lootToast", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Fabric_Linen_01", text = WHITE_Q .. "+" .. L("Etoffe runique", "Runecloth") .. "|r |cffffffffx4|r   12" .. COIN_S },
    { icon = I .. "INV_Helmet_03", text = RARE .. "+" .. L("Heaume de tyrannie", "Crown of Tyranny") .. "|r   14" .. COIN_G .. "  |cff9d9d9d" .. L("HV", "AH") .. "|r" },
    { icon = I .. "INV_Misc_Coin_01", text = "|cffffffff+|r 38" .. COIN_S } },
    caption = L("Chaque ligne apparaît, remonte un peu et s'efface.", "Each line appears, rises a little and fades out.") }
end)
P("buyBack", function()
  return { kind = "list", title = L("Vendu par erreur ?", "Sold by mistake?"), rows = {
    { icon = I .. "INV_Helmet_03", text = helm(), right = gold(L("Racheter", "Buy back")) },
    { text = soft(L("Il t'améliorait : +16.4 pour ta spé", "It was an upgrade: +16.4 for your spec")) } },
    caption = L("À côté du marchand, quand tu viens de vendre un objet utile.", "Next to the vendor, when you just sold a useful item.") }
end)
P("destroyWarn", function()
  return { kind = "list", title = L("Cet objet sert encore", "This item is still useful"), rows = {
    { text = "|cffff7f3f• " .. L("Pour ta quête « Un don de laine »", "For your quest « A Donation of Wool »") .. "|r" },
    { text = "|cffff7f3f• " .. L("Sert à ton métier : Couture", "Used by your profession: Tailoring") .. "|r" },
    { text = "|cffbbbbbb• " .. L("Ton familier le mange", "Your pet eats it") .. "|r" } },
    caption = L("Sous la fenêtre « Détruire ? » du jeu.", "Under the game's \"Destroy?\" window.") }
end)
