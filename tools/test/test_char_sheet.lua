-- Fiche du personnage du jeu (demandé le 09/12/2026) : plus de niveau d'objet, de « +X % » ni de flèche verte sur
-- les pièces ; la case d'enchantement à côté de chaque pièce. Dessin du 10/12/2026 (capture à l'appui) : en bas de la
-- pièce, à 4 px ; enchantement posé : image officielle (icône de son sort), contour bleu ; manquant : « + » doré,
-- contour sombre ; ce qu'il faut poser et sa recette au survol
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Points d'ancrage retenus (le dernier posé) pour vérifier le côté de chaque case
local proto = getmetatable(UIParent)
rawset(proto, "SetPoint", function(self, p, rel, rp, x, y) rawset(self, "_pt", { p, rel, rp, x, y }); return self end)
rawset(proto, "SetColorTexture", function(self, r, g, b) rawset(self, "_rgb", { r, g, b }) end)
rawset(proto, "SetDesaturated", function(self, v) rawset(self, "_desat", v and true or false) end)
rawset(proto, "SetTexture", function(self, t) rawset(self, "_tex", t) end)
-- Icônes : celle d'un sort et celle d'un objet se distinguent
C_Spell = C_Spell or {}
C_Spell.GetSpellTexture = function(id) return "sort:" .. tostring(id) end
C_Item = C_Item or {}
C_Item.GetItemIconByID = function(id) return "objet:" .. tostring(id) end

local NAMES = {
  [1] = "CharacterHeadSlot", [2] = "CharacterNeckSlot", [3] = "CharacterShoulderSlot", [15] = "CharacterBackSlot",
  [5] = "CharacterChestSlot", [9] = "CharacterWristSlot", [10] = "CharacterHandsSlot", [6] = "CharacterWaistSlot",
  [7] = "CharacterLegsSlot", [8] = "CharacterFeetSlot", [11] = "CharacterFinger0Slot", [12] = "CharacterFinger1Slot",
  [13] = "CharacterTrinket0Slot", [14] = "CharacterTrinket1Slot", [16] = "CharacterMainHandSlot",
  [17] = "CharacterSecondaryHandSlot", [18] = "CharacterRangedSlot",
}
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent); CharacterFrame._shown = true
PaperDollFrame = CreateFrame("Frame", "PaperDollFrame", CharacterFrame)
for _, n in pairs(NAMES) do local b = CreateFrame("Button", n, PaperDollFrame); b.BorderFrame = CreateFrame("Frame", nil, b); b.popoutButton = CreateFrame("Button", nil, b); b.popoutButton:Hide() end
-- Case des munitions : cadre sans nom dans le fond, icône, bordure du bouton
CharacterAmmoSlot = CreateFrame("Button", "CharacterAmmoSlot", PaperDollFrame)
local ammoBack, ammoIcon, ammoNormal = CharacterAmmoSlot:CreateTexture(), CharacterAmmoSlot:CreateTexture(), CharacterAmmoSlot:CreateTexture()
ammoBack.GetAtlas = function() return "UI-Character-Info-GearSlotSmall" end
ammoIcon.GetAtlas = function() return nil end
CharacterAmmoSlot.GetRegions = function() return ammoBack, ammoIcon end
CharacterAmmoSlot.GetNormalTexture = function() return ammoNormal end
CharacterModelScene = CreateFrame("ModelScene", "CharacterModelScene", PaperDollFrame)
for _, k in ipairs({ "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight", "BackgroundOverlay" }) do CharacterModelScene[k] = CharacterModelScene:CreateTexture() end
for _, k in ipairs({ "BackgroundTopLeft", "BackgroundBotRight" }) do CharacterModelScene[k]:SetDesaturated(true) end
rawset(proto, "SetAlpha", function(self, a) rawset(self, "_a", a) end)

-- Une amélioration en jeu pour la tête seulement
local realBest = ns.BestInGame
ns.BestInGame = function() return { { group = { slots = { 1 } }, list = { { pct = 12 } } } } end
ns.opts.charSheet = true
-- Allure de la page Équipement (22/12/2026, « j'aimerais que la fenêtre officielle ressemble à celle de mon addon »)
do
  ns:UpdateCharacterSheet()
  local head, P = CharacterHeadSlot, ns._SheetPlates
  check("décor de la race en couleurs, voile du jeu caché", CharacterModelScene.BackgroundTopLeft._desat == false and CharacterModelScene.BackgroundOverlay._a == 0)
  check("cadre ouvragé caché, bord fin de la qualité", head.BorderFrame._a == 0 and P[head] and P[head]:IsShown() and P[head].edges[1]._rgb[3] == 0.87)
  check("gain possible sur la tête, pas ailleurs", P[head].gain:GetText() == "+12%" and (P[CharacterChestSlot].gain:GetText() or "") == "", P[head].gain:GetText())
  check("munitions : cadre ouvragé caché, icône gardée, bord fin", ammoBack._a == 0 and ammoNormal._a == 0 and rawget(ammoIcon, "_a") ~= 0 and P[CharacterAmmoSlot] and P[CharacterAmmoSlot]:IsShown())
  local miss, good = nil, CharacterChestSlot.WFOEnchBox
  for _, n in pairs(NAMES) do local b = _G[n].WFOEnchBox; if b:IsShown() and b.state == "missing" then miss = b end end
  local R = ns.ENCH_BOX_COLORS.missing
  check("enchantement manquant : bord rouge, ce qu'il faut poser en gris", miss and miss.edge._rgb[1] == R[1] and miss.edge._rgb[2] == R[2] and (not miss.icon._shown or miss.icon._desat == true))
  check("case au milieu du côté, à 5 px", good._pt[1] == "LEFT" and good._pt[3] == "RIGHT" and good._pt[4] == 5)
  CharacterChestSlot.popoutButton:Show(); ns:UpdateCharacterSheet()
  check("flèche des ensembles du jeu ouverte : la case lui laisse la place", not good:IsShown())
  CharacterChestSlot.popoutButton:Hide(); ns:UpdateCharacterSheet(); check("… et revient", good:IsShown())
  ns:SetConfort("charSheetLook", false); ns:UpdateCharacterSheet()
  check("coupé : le cadre des munitions revient", ammoBack._a == 1 and ammoNormal._a == 1 and not P[CharacterAmmoSlot]:IsShown())
  check("coupé : la fenêtre du jeu revient", head.BorderFrame._a == 1 and not P[head]:IsShown() and CharacterModelScene.BackgroundTopLeft._desat == true)
end

local plain = true
for _, n in pairs(NAMES) do
  local b = _G[n]
  if rawget(b, "WFOIlvl") or rawget(b, "WFOPip") or rawget(b, "WFOEnch") or rawget(b, "WFOUp") then plain = false end
end
check("plus de niveau d'objet, de pourcentage, de « E » ni de flèche verte sur les pièces", plain)

-- Cases d'enchantement : comparées aux conseils d'enchantement de l'addon
local adv = {}
for _, x in ipairs(ns:EnchantAdvice()) do adv[x.slot] = x end
local chest = CharacterChestSlot.WFOEnchBox
check("torse enchanté : case avec l'icône de l'enchantement", chest:IsShown() and chest.icon._shown and not chest.plus._shown
  and type(chest.title) == "string" and chest.title ~= "" and not chest.icon._desat)
local C = ns.ENCH_SHEET_EDGES
local function edgeIs(box, c) local e = box.edge._rgb; return e and e[1] == c[1] and e[2] == c[2] and e[3] == c[3] end
check("étoile de la case : seulement le meilleur", chest.star:IsShown() == (adv[5].top and true or false))
check("torse enchanté : contour bleu", edgeIs(chest, C.on) and (chest.state == "best" or chest.state == "better"))
-- Image officielle (capture du 10/12/2026) : le métier d'Enchantement pour un enchantement d'enchanteur, l'objet posé
-- pour un renfort ou une lunette ; jamais l'icône du sort de l'effet (logo « W » de Forever quand il n'en a pas)
local en = ns.EnchantByEffect(ns.GetEnchantID(EQUIPPED[5]))
local want = en and (en.nameEN:find("^Enchant") and "Interface\\Icons\\Trade_Engraving" or ("objet:" .. tostring(en.item)))
check("torse (" .. tostring(en and en.nameEN) .. ") : icône officielle (" .. tostring(want) .. ")", want and chest.icon._tex == want)
local chestEnch
for _, x in ipairs({ ns.EnchantByEffect(1891), ns.EnchantByEffect(24) }) do if x and x.nameEN:find("^Enchant") then chestEnch = x; break end end
check("enchantement d'enchanteur (" .. tostring(chestEnch and chestEnch.nameEN) .. ") : icône du métier d'Enchantement",
  chestEnch and ns._EnchantIcon(chestEnch) == "Interface\\Icons\\Trade_Engraving")
local kit, scope
for _, x in ipairs({ ns.EnchantByEffect(15), ns.EnchantByEffect(30) }) do if x.nameEN:find("Kit") then kit = x else scope = x end end
check("renfort et lunette : icône de leur objet", ns._EnchantIcon(kit) == "objet:2304" and ns._EnchantIcon(scope) == "objet:4405")
local noSpellIcon = true
for slot, n in pairs(NAMES) do local t = _G[n].WFOEnchBox and _G[n].WFOEnchBox.icon._tex; if t and tostring(t):find("^sort:") then noSpellIcon = false end end
check("aucune case avec l'icône du sort de l'effet", noSpellIcon)
local missing, missOk, recipeOk, lastMissing = 0, true, true, nil
for slot, n in pairs(NAMES) do
  local x = adv[slot]
  local box = _G[n].WFOEnchBox
  if x and x.status == "missing" then
    missing = missing + 1; lastMissing = box
    -- « + » doré dans un contour sombre (ce qu'il faut poser : au survol)
    local look = box.plus._shown and not box.icon._shown
    if not (box:IsShown() and look and box.state == "missing" and edgeIs(box, C.off) and box.title:find("^Sans ")) then missOk = false end
    -- Survol : l'enchantement à poser, sa recette et comment l'avoir
    local pick = ns:EnchantPick(x)
    if not (box.sub and box.sub:find("À poser : ", 1, true) and box.sub:find(ns:EnchantName(pick), 1, true)) then recipeOk = false end
    local r = ns.EnchantRecipe(pick)
    if r and not box.sub:find("Recette : ", 1, true) then recipeOk = false end
  end
end
check("enchantement utile manquant : « + » doré, contour sombre (" .. missing .. " pièces)", missing > 0 and missOk)
check("enchantement manquant : quoi poser et sa recette au survol", missing > 0 and recipeOk)
print("  exemple :", lastMissing and lastMissing.title, lastMissing and lastMissing.sub)
check("bijou (rien à poser) : pas de case", adv[13] == nil and not CharacterTrinket0Slot.WFOEnchBox:IsShown())
check("total sous le personnage sans « (E) »", ns.avgText._text:find(missing .. " à enchanter") ~= nil
  and not ns.avgText._text:find("(E)", 1, true))

-- Case tournée vers le personnage : à droite des pièces de gauche, à gauche des pièces de droite, au-dessus des armes
local function side(n) local pt = _G[n].WFOEnchBox._pt; return pt and pt[1] .. ">" .. pt[3] .. ":" .. tostring(pt[4]) end
check("case de la tête à droite de la pièce, en bas, à 4 px", side("CharacterHeadSlot") == "BOTTOMLEFT>BOTTOMRIGHT:4")
check("case des pieds à gauche de la pièce, en bas, à 4 px", side("CharacterFeetSlot") == "BOTTOMRIGHT>BOTTOMLEFT:-4")
check("case de l'arme au-dessus de la pièce", side("CharacterMainHandSlot") == "BOTTOM>TOP:0")

-- Survol : nom de l'enchantement ; clic : FORGEVER ouvert sur la pièce
local lines = {}
rawset(GameTooltip, "AddLine", function(_, t) lines[#lines + 1] = t end)
chest._scripts.OnEnter(chest)
check("survol : nom de l'enchantement posé", lines[1] == chest.title)
local opened
local realShow = ns.ShowHubSlot
ns.ShowHubSlot = function(_, slot) opened = slot end
chest._scripts.OnClick(chest)
check("clic : FORGEVER ouvert sur le torse", opened == 5)
ns.ShowHubSlot = realShow

-- Pièce verrouillée : cadenas
ns:ToggleLock(1)
ns:UpdateCharacterSheet()
check("tête verrouillée : cadenas", CharacterHeadSlot.WFOLock:IsShown())
ns:ToggleLock(1)

-- Réglage coupé : plus aucun repère (hors cadenas)
ns.opts.charSheet = false
ns:UpdateCharacterSheet()
local none = true
for _, n in pairs(NAMES) do local b = _G[n]; if b.WFOEnchBox:IsShown() or b.WFOStar:IsShown() then none = false end end
check("réglage coupé : ni étoile, ni case", none)
ns.opts.charSheet = true
ns.BestInGame = realBest

-- Page Équipement de FORGEVER : même case, même contenu
local info = ns:EnchantBoxInfo(5, EQUIPPED[5], adv[5])
check("page Équipement : même enchantement pour le torse", info and info.title == chest.title and info.icon ~= nil and info.state == chest.state)

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") else print("OK fiche du personnage : cases d'enchantement (image officielle, « + » doré), avec la recette") end
