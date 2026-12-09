-- Fiche du personnage du jeu (demandé le 09/12/2026) : plus de niveau d'objet ni de « +X % » sur les pièces ;
-- une flèche verte quand il existe mieux, et la case d'enchantement à côté de chaque pièce, comme sur la page
-- Équipement de FORGEVER (enchantement posé, ou « + » quand il manque quelque chose d'utile)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Points d'ancrage retenus (le dernier posé) pour vérifier le côté de chaque case
local proto = getmetatable(UIParent)
rawset(proto, "SetPoint", function(self, p, rel, rp, x, y) rawset(self, "_pt", { p, rel, rp, x, y }); return self end)

local NAMES = {
  [1] = "CharacterHeadSlot", [2] = "CharacterNeckSlot", [3] = "CharacterShoulderSlot", [15] = "CharacterBackSlot",
  [5] = "CharacterChestSlot", [9] = "CharacterWristSlot", [10] = "CharacterHandsSlot", [6] = "CharacterWaistSlot",
  [7] = "CharacterLegsSlot", [8] = "CharacterFeetSlot", [11] = "CharacterFinger0Slot", [12] = "CharacterFinger1Slot",
  [13] = "CharacterTrinket0Slot", [14] = "CharacterTrinket1Slot", [16] = "CharacterMainHandSlot",
  [17] = "CharacterSecondaryHandSlot", [18] = "CharacterRangedSlot",
}
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent); CharacterFrame._shown = true
PaperDollFrame = CreateFrame("Frame", "PaperDollFrame", CharacterFrame)
for _, n in pairs(NAMES) do CreateFrame("Button", n, PaperDollFrame) end

-- Une amélioration en jeu pour la tête seulement
local realBest = ns.BestInGame
ns.BestInGame = function() return { { group = { slots = { 1 } }, list = { { pct = 12 } } } } end
ns.opts.charSheet = true
ns:UpdateCharacterSheet()

local plain = true
for _, n in pairs(NAMES) do
  local b = _G[n]
  if rawget(b, "WFOIlvl") or rawget(b, "WFOPip") or rawget(b, "WFOEnch") then plain = false end
end
check("plus de niveau d'objet, de pourcentage ni de « E » sur les pièces", plain)
check("flèche verte sur la tête (il existe mieux), pas sur les jambes",
  CharacterHeadSlot.WFOUp:IsShown() and not CharacterLegsSlot.WFOUp:IsShown())

-- Cases d'enchantement : comparées aux conseils d'enchantement de l'addon
local adv = {}
for _, x in ipairs(ns:EnchantAdvice()) do adv[x.slot] = x end
local chest = CharacterChestSlot.WFOEnchBox
check("torse enchanté : case avec l'icône de l'enchantement", chest:IsShown() and chest.icon._shown and not chest.plus._shown
  and type(chest.title) == "string" and chest.title ~= "")
local missing, plusOk = 0, true
for slot, n in pairs(NAMES) do
  local x = adv[slot]
  local box = _G[n].WFOEnchBox
  if x and x.status == "missing" then
    missing = missing + 1
    if not (box:IsShown() and box.plus._shown and not box.icon._shown and box.title:find("^Sans ")) then plusOk = false end
  end
end
check("enchantement utile manquant : case « + » (" .. missing .. " pièces)", missing > 0 and plusOk)
check("bijou (rien à poser) : pas de case", adv[13] == nil and not CharacterTrinket0Slot.WFOEnchBox:IsShown())
check("total sous le personnage sans « (E) »", ns.avgText._text:find(missing .. " à enchanter") ~= nil
  and not ns.avgText._text:find("(E)", 1, true))

-- Case tournée vers le personnage : à droite des pièces de gauche, à gauche des pièces de droite, au-dessus des armes
local function side(n) local pt = _G[n].WFOEnchBox._pt; return pt and pt[1] .. ">" .. pt[3] end
check("case de la tête à droite de la pièce", side("CharacterHeadSlot") == "BOTTOMLEFT>BOTTOMRIGHT")
check("case des pieds à gauche de la pièce", side("CharacterFeetSlot") == "BOTTOMRIGHT>BOTTOMLEFT")
check("case de l'arme au-dessus de la pièce", side("CharacterMainHandSlot") == "BOTTOM>TOP")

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

-- Pièce verrouillée : pas de flèche
ns:ToggleLock(1)
ns:UpdateCharacterSheet()
check("tête verrouillée : cadenas, pas de flèche", CharacterHeadSlot.WFOLock:IsShown() and not CharacterHeadSlot.WFOUp:IsShown())
ns:ToggleLock(1)

-- Réglage coupé : plus aucun repère (hors cadenas)
ns.opts.charSheet = false
ns:UpdateCharacterSheet()
local none = true
for _, n in pairs(NAMES) do local b = _G[n]; if b.WFOUp:IsShown() or b.WFOEnchBox:IsShown() or b.WFOStar:IsShown() then none = false end end
check("réglage coupé : ni flèche, ni étoile, ni case", none)
ns.opts.charSheet = true
ns.BestInGame = realBest

-- Page Équipement de FORGEVER : même case, même contenu
local info = ns:EnchantBoxInfo(5, EQUIPPED[5], adv[5])
check("page Équipement : même enchantement pour le torse", info and info.title == chest.title and info.icon ~= nil)

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") else print("OK fiche du personnage : flèche verte et cases d'enchantement") end
