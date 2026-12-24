-- Infobulle au-dessus d'une fenêtre de l'addon : fond plein, puis le fond du jeu rendu (captures du 24/12/2026)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS
local function tipLike(owner)
  local color = { 0.09, 0.09, 0.19, 0.8 }
  local t = { NineSlice = {
    GetCenterColor = function() return color[1], color[2], color[3], color[4] end,
    SetCenterColor = function(_, r, g, b, a) color = { r, g, b, a } end } }
  t.GetOwner = function() return owner end
  return t, function() return color[4] end
end
local function frame(name, parent) return { GetName = function() return name end, GetParent = function() return parent end } end
local hub = frame("WFOHubFrame", frame("UIParent"))
local row = frame(nil, frame(nil, hub))
local tip, alpha = tipLike(row)
ns._SolidTip(tip)
check("infobulle d'une ligne de nos pages : fond plein", alpha() == 1, alpha())
ns._SolidTip(tip)
ns._SolidTipRestore(tip)
check("fermée : le fond du jeu est rendu, même après deux affichages", alpha() == 0.8, alpha())
local cmp, alphaC = tipLike(tip)
ns._SolidTip(tip); ns._SolidTip(cmp)
check("infobulle de comparaison : fond plein elle aussi", alphaC() == 1, alphaC())
ns._SolidTipRestore(cmp); ns._SolidTipRestore(tip)
local other, alphaO = tipLike(frame("ActionButton1", frame("UIParent")))
ns._SolidTip(other)
check("infobulle d'un bouton du jeu : rien n'est changé", alphaO() == 0.8, alphaO())
-- la même infobulle passe d'une de nos fenêtres à un cadre du jeu sans se fermer
local owner = row
local moving, alphaM = tipLike(nil)
moving.GetOwner = function() return owner end
ns._SolidTip(moving); owner = frame("ActionButton1"); ns._SolidTip(moving)
check("passée sur un cadre du jeu sans se fermer : fond du jeu", alphaM() == 0.8, alphaM())
local bag = tipLike(frame(nil, frame("WFOLieux_Sacs")))
ns._SolidTip(bag)
check("fenêtre des sacs : fond plein", bag.NineSlice.GetCenterColor() ~= nil and select(4, bag.NineSlice.GetCenterColor()) == 1)
local bare = { GetOwner = function() return row end }
check("infobulle sans fond réglable : aucune erreur", pcall(ns._SolidTip, bare) and pcall(ns._SolidTipRestore, bare))
local opaque, alphaP = tipLike(row); opaque.NineSlice.SetCenterColor(nil, 0, 0, 0, 1)
ns._SolidTip(opaque); ns._SolidTipRestore(opaque)
check("déjà plein : laissé tel quel", alphaP() == 1)
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("FOND DES INFOBULLES OK")
