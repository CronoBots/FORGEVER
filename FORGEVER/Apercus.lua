local ADDON, ns = ...

-- Aperçu au survol d'un réglage (25/12/2026 : « j'aimerais avoir un guide qui affiche un aperçu de chaque option possible
-- avec l'addon » ; choix : « Aperçu au survol »). Sous l'infobulle d'un réglage, un petit cadre montre ce que l'option
-- affiche, dessiné par l'addon avec un exemple : aucune image à télécharger, rien à refaire quand une page change.
-- Un aperçu est une fonction qui rend sa description (lue au survol : la langue est alors connue) :
--   { kind = "tip",   title = nom de l'objet, lines = { ligne… } }           une infobulle d'objet ou de PNJ
--   { kind = "icons", icons = { { icon, tl, tr, bl, br, grey, red, dim, border } … }, caption = texte }   des cases de sac
--   { kind = "msg",   lines = { ligne… } }                                    un message à l'écran
--   { kind = "list",  rows = { { icon, text, right } … } }                    des lignes avec une icône
-- Une ligne est un texte, ou { gauche, droite }. Les lignes que l'option AJOUTE portent leurs vraies couleurs ; celles du
-- jeu sont en gris, pour qu'on voie d'un coup d'œil ce qui change.
-- Réglage « settingsPreview » (Réglages › Général) : coupé, seule l'infobulle du réglage reste.

local SPECS = {}
local KINDS = { tip = true, icons = true, msg = true, list = true }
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
  frame = f
  return f
end

local function hideAll(f)
  f.title:Hide(); f.caption:Hide()
  for i = 1, MAX_LINES do f.left[i]:Hide(); f.right[i]:Hide(); f.rowIcon[i]:Hide() end
  for i = 1, MAX_ICONS do f.icons[i]:Hide() end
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
      l:SetPoint("TOPLEFT", x, y); l:SetJustifyH("LEFT"); l:SetWidth(right and (WIDTH - x - PAD - 70) or (WIDTH - x - PAD))
    end
    l:SetText(tostring(left or "")); l:Show()
    if right and not big then
      r:SetPoint("TOPRIGHT", -PAD, y); r:SetWidth(70); r:SetText(tostring(right)); r:Show()
    end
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
    y = putLines(f, s.rows, y)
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
  return { kind = "tip", title = helm(), lines = { a, b, blue("FORGEVER"),
    { L("Maîtrise des bêtes", "Beast Mastery") .. "  55.2", green("+16.4 (+2.5 %)") },
    L("Meilleur : ", "Best: ") .. EPIC .. L("[Casque de traqueur de dragon]", "[Dragonstalker's Helm]") .. "|r " .. soft(L("(rang 13)", "(rank 13)")) } }
end)
P("tooltipBis", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a,
    gold("BiS") .. " " .. L("avant raid", "pre-raid"),
    { "|cffabd473" .. L("Chasseur", "Hunter") .. "|r · " .. L("Précision", "Marksmanship"), soft("n° 2") },
    { "|cfff58cba" .. L("Paladin", "Paladin") .. "|r · " .. L("Vindicte", "Retribution"), soft("n° 4") } } }
end)
P("itemCounts", function()
  return { kind = "tip", title = WHITE_Q .. L("Étoffe runique", "Runecloth") .. "|r", lines = {
    G(L("Composant d'artisanat", "Crafting reagent")),
    { L("Drakotan (sacs 40, banque 120)", "Drakotan (bags 40, bank 120)"), "160" },
    { L("Jin'sora (courrier)", "Jin'sora (mail)"), "20" },
    { L("Banque de guilde", "Guild bank"), "200" },
    { gold("Total"), gold("380") } } }
end)
P("npcLoot", function()
  return { kind = "tip", title = WHITE_Q .. "Balnazzar|r", lines = { G(L("Niveau 62 · Démon (Élite)", "Level 62 · Demon (Elite)")),
    blue(L("Ce qu'il donne pour toi", "What it drops for you")),
    { helm(), green("+2.5 %") },
    { RARE .. L("Bottes des arpenteurs", "Wanderer's Boots") .. "|r", green("+1.1 %") } } }
end)
P("useQuest", function()
  return { kind = "tip", title = WHITE_Q .. L("Sang de héros", "Blood of Heroes") .. "|r", lines = { G(L("Objet de quête", "Quest item")),
    gold(L("Quête : ", "Quest: ")) .. L("L'armure du champion (2/5)", "The Champion's Armor (2/5)") } }
end)
P("useProf", function()
  return { kind = "tip", title = WHITE_Q .. L("Étoffe runique", "Runecloth") .. "|r", lines = { G(L("Composant d'artisanat", "Crafting reagent")),
    green(L("Couture : 14 recettes (les tiennes)", "Tailoring: 14 recipes (yours)")),
    L("Secourisme : 2 recettes", "First Aid: 2 recipes"),
    soft(L("Jin'sora : Travail du cuir", "Jin'sora: Leatherworking")) } }
end)
P("useCap", function()
  return { kind = "tip", title = WHITE_Q .. L("Cuir robuste", "Rugged Leather") .. "|r", lines = {
    green(L("Travail du cuir : 31 recettes", "Leatherworking: 31 recipes")),
    L("Couture : 4 recettes", "Tailoring: 4 recipes"),
    L("Forge : 2 recettes", "Blacksmithing: 2 recipes"),
    soft(L("Maj : 3 autres usages", "Shift: 3 more uses")) } }
end)
P("useNone", function()
  return { kind = "tip", title = WHITE_Q .. L("Griffe émoussée", "Blunt Claw") .. "|r", lines = {
    G(L("Prix de vente : 4 ", "Sell price: 4 ") .. COIN_S), soft(L("Aucun usage trouvé pour toi", "No use found for you")) } }
end)
P("useAlt", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, G(L("Lié quand équipé", "Binds when equipped")),
    green(L("Améliore Jin'sora : +3.4 %", "Upgrade for Jin'sora: +3.4%")) } }
end)
P("useClass", function()
  return { kind = "tip", title = WHITE_Q .. L("Poudre des arcanes", "Arcane Powder") .. "|r", lines = { G(L("Composant", "Reagent")),
    "|cff69ccf0" .. L("Mage", "Mage") .. "|r : " .. L("Illumination des arcanes", "Arcane Brilliance") } }
end)
P("useTool", function()
  return { kind = "tip", title = WHITE_Q .. L("Marteau de forgeron", "Blacksmith Hammer") .. "|r", lines = { G(L("Outil", "Tool")),
    L("Forge : 212 recettes", "Blacksmithing: 212 recipes"), L("Ingénierie : 48 recettes", "Engineering: 48 recipes") } }
end)
P("useSpecial", function()
  return { kind = "tip", title = WHITE_Q .. L("Coffret en thorium", "Thorium Lockbox") .. "|r", lines = { G(L("Verrouillé", "Locked")),
    red(L("Crochetage 225 : il te manque 40 points", "Lockpicking 225: you are 40 points short")) } }
end)
P("useFood", function()
  return { kind = "tip", title = WHITE_Q .. L("Miche de pain", "Homemade Bread") .. "|r", lines = {
    G(L("Utiliser : Rend 2148 points de vie en 30 s", "Use: Restores 2148 health over 30 sec")),
    green(L("46 % de ta vie", "46% of your health")) } }
end)
P("usePet", function()
  return { kind = "tip", title = WHITE_Q .. L("Viande rôtie", "Roasted Meat") .. "|r", lines = { G(L("Nourriture", "Food")),
    green(L("Hurlesang en mange : très nourrissant", "Hurlesang eats it: very filling")) } }
end)
P("shortStats", function()
  return { kind = "tip", title = helm(), lines = {
    G(L("Équipé : Augmente de 1 % vos chances de toucher", "Equip: Improves your chance to hit by 1%")),
    soft(L("devient", "becomes")), green(L("+1 % Toucher", "+1% Hit")) } }
end)
P("tipItemLevel", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { gold(L("Niveau d'objet 63", "Item Level 63")), a } }
end)
P("deValue", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, { L("Désenchantement", "Disenchant"), "≈ 3 " .. COIN_G .. " 40 " .. COIN_S } } }
end)
P("sellWhere", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a,
    { L("Prix de vente aux marchands", "Sell price to vendors"), "2 " .. COIN_G .. " 60 " .. COIN_S },
    { L("Prix de vente à l'HV", "Sell price at the AH"), green("14 " .. COIN_G) .. soft(" · 25/12") } } }
end)
P("deMats", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, blue(L("Désenchantement", "Disenchant")),
    { RARE .. L("Grand éclat brillant", "Large Brilliant Shard") .. "|r", "99 %" },
    { EPIC .. L("Cristal de nexus", "Nexus Crystal") .. "|r", "1 %" } } }
end)
P("recipeTip", function()
  return { kind = "tip", title = UNCO .. L("Patron : sac en étoffe runique", "Pattern: Runecloth Bag") .. "|r", lines = { G(L("Couture (260)", "Tailoring (260)")),
    green(L("Tu la connais déjà", "You already know it")), L("Jin'sora : peut l'apprendre", "Jin'sora: can learn it"),
    soft(L("Guilde : Brennos, Kern", "Guild: Brennos, Kern")) } }
end)
P("bossDrops", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a,
    "|T" .. I .. "INV_Misc_Bag_10:0|t " .. gold("Balnazzar") .. " · " .. L("Stratholme, Grande porte", "Stratholme, Main Gate") } }
end)
P("questLeftTip", function()
  return { kind = "tip", title = WHITE_Q .. L("Clé du coffre de Jordan", "Jordan's Chest Key") .. "|r", lines = { G(L("Objet de quête", "Quest item")),
    red(L("Quête finie : tu peux le jeter", "Quest done: you can throw it away")) } }
end)
P("ownBetter", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a,
    "|cffff8080" .. L("Tu possèdes mieux :", "You own better:") .. "|r " .. EPIC .. L("[Casque de traqueur de dragon]", "[Dragonstalker's Helm]") .. "|r " .. soft(L("· banque", "· bank")) } }
end)
P("nodeSkillTip", function()
  return { kind = "tip", title = WHITE_Q .. L("Filon de thorium riche", "Rich Thorium Vein") .. "|r", lines = {
    { L("Minage 275", "Mining 275"), green(L("toi : 290", "you: 290")) } } }
end)
P("unitTarget", function()
  return { kind = "tip", title = "|cffc79c6e" .. "Brennos" .. "|r", lines = { G(L("Guerrier Tauren de niveau 60", "Level 60 Tauren Warrior")),
    L("Cible : ", "Target: ") .. red("Balnazzar") } }
end)
P("tomeTip", function()
  return { kind = "tip", title = UNCO .. L("Grimoire de Tourment (rang 4)", "Grimoire of Torment (Rank 4)") .. "|r", lines = { G(L("Marcheur du Vide", "Voidwalker")),
    green(L("Déjà appris par ton démon", "Already learned by your demon")) } }
end)
P("noteTip", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, gold(L("Ta note : ", "Your note: ")) .. L("à garder pour le JcJ", "keep for PvP"),
    soft(L("Liste : Souhaits", "List: Wishes")) } }
end)
P("crateTip", function()
  return { kind = "tip", title = WHITE_Q .. L("Caisse détournée", "Diverted Crate") .. "|r", lines = {
    { L("Lot le moins cher", "Cheapest batch"), "1 " .. COIN_G .. " 20 " .. COIN_S }, soft(L("10 lingots de fer", "10 iron bars")) } }
end)
P("hideAppearance", function()
  local a = gameHelm()
  return { kind = "tip", title = helm(), lines = { a, "|cff606060" .. L("Apparence non collectée", "Appearance not collected") .. "|r  " .. red(L("← retirée", "← removed")) } }
end)

-- Cases des sacs
P("bagIlvl", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", bl = "|cff0070dd63|r" }, { icon = I .. "INV_Sword_27", bl = "|cffa335ee71|r" }, { icon = I .. "INV_Fabric_PurpleFire_01" } },
    caption = L("Le niveau de l'objet en bas à gauche, de la couleur de sa qualité.", "The item level at the bottom left, in its quality colour.") }
end)
P("bagGreyJunk", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Bone_01", grey = true }, { icon = I .. "INV_Misc_Pelt_Wolf_01", grey = true }, { icon = I .. "INV_Potion_54" } },
    caption = L("Ce qui part chez le marchand se voit tout de suite.", "What goes to the vendor stands out at once.") }
end)
P("bagUnusable", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Chest_Plate04", red = true }, { icon = I .. "INV_Scroll_03", red = true }, { icon = I .. "INV_Helmet_03" } },
    caption = L("En rouge : pas pour ta classe, ton niveau, ou recette déjà connue.", "In red: not for your class or level, or a recipe you know.") }
end)
P("bagFade", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Bone_01" }, { icon = I .. "INV_Misc_Key_03", dim = true }, { icon = I .. "INV_Misc_Rune_01", dim = true } },
    caption = L("Chez un marchand : ce qui ne se vend pas s'assombrit.", "At a vendor: what cannot be sold goes dark.") }
end)
P("bagSetMark", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", border = { 0.25, 0.6, 1 } }, { icon = I .. "INV_Sword_27", border = { 0.25, 0.6, 1 } }, { icon = I .. "INV_Potion_54" } },
    caption = L("Cadre bleu : la pièce fait partie d'un de tes ensembles.", "Blue frame: the piece belongs to one of your sets.") }
end)
P("bagBoE", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Helmet_03", tr = "|cff40ff40" .. L("LqE", "BoE") .. "|r" }, { icon = I .. "INV_Sword_27" } },
    caption = L("Pas encore lié : il peut se vendre ou s'échanger.", "Not bound yet: it can still be sold or traded.") }
end)
P("bagPurpose", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Bone_01", bl = "|cffffd100!|r" }, { icon = I .. "INV_Fabric_PurpleFire_01", bl = "|cff40ff40" .. L("M", "P") .. "|r" },
      { icon = I .. "INV_Box_01", bl = "|cff3fc7eb" .. L("O", "O") .. "|r" }, { icon = I .. "INV_Misc_Pelt_Wolf_01", bl = "|cff9a9a9a–|r" } },
    caption = L("Un signe par usage : quête, ton métier, à ouvrir, aucun usage.", "One sign per use: quest, your profession, to open, no use.") }
end)
P("bagsFull", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Bone_01", text = soft(L("Griffe émoussée", "Blunt Claw")), right = L("à vendre", "sell") },
    { icon = I .. "INV_Misc_Pelt_Wolf_01", text = soft(L("Peau abîmée", "Ruined Pelt")), right = L("à vendre", "sell") },
    { icon = I .. "INV_Potion_54", text = L("Potion de soins mineure ×3", "Minor Healing Potion ×3"), right = L("à boire", "drink") } },
    caption = L("Sacs pleins : ce qui libère une place, le moins utile d'abord.", "Bags full: what frees a slot, least useful first.") }
end)
P("quiverAmmo", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Quiver_09", br = "3200" } },
    caption = L("Toutes tes flèches, pas seulement celles du carquois.", "All your arrows, not only the quiver's.") }
end)

-- Butin
P("lootAlert", function()
  return { kind = "msg", lines = { green(L("Amélioration ramassée !", "Upgrade looted!")), helm() .. "  " .. green("+2.5 %") } }
end)
P("lootToast", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Fabric_PurpleFire_01", text = WHITE_Q .. L("Étoffe runique", "Runecloth") .. "|r ×4", right = "12 " .. COIN_S },
    { icon = I .. "INV_Helmet_03", text = helm(), right = "14 " .. COIN_G },
    { icon = I .. "INV_Misc_Coin_01", text = gold(L("Or ramassé", "Gold looted")), right = "38 " .. COIN_S } },
    caption = L("Chaque ligne apparaît, remonte un peu et s'efface.", "Each line appears, rises a little and fades out.") }
end)
P("buyBack", function()
  return { kind = "list", rows = { { icon = I .. "INV_Helmet_03", text = helm(), right = green(L("Racheter", "Buy back")) } },
    caption = L("À côté du marchand, quand tu viens de vendre un objet utile.", "Next to the vendor, when you just sold a useful item.") }
end)
P("destroyWarn", function()
  return { kind = "msg", lines = { red(L("Cet objet sert encore", "This item is still useful")), L("Quête : L'armure du champion", "Quest: The Champion's Armor") } }
end)
