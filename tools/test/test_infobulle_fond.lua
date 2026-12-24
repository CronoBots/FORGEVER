-- Infobulle au-dessus d'une fenêtre de l'addon : un aplat plein dessous, retiré dès qu'elle quitte nos fenêtres
-- (captures du 24/12/2026 : le texte de la page traversait l'infobulle)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS
local function tipLike(owner)
  local t = { made = 0 }
  t.GetOwner = function() return owner end
  t.CreateTexture = function(_, _, layer, _, sub)
    t.made = t.made + 1
    local x = { shown = true, layer = layer, sub = sub }
    function x:SetPoint() end
    function x:SetColorTexture(r, g, b, a) self.a = a end
    function x:Show() self.shown = true end
    function x:Hide() self.shown = false end
    return x
  end
  return t
end
local function on(t) local p = ns._SolidTipPlate(t); return p ~= nil and p.shown end
local function frame(name, parent) return { GetName = function() return name end, GetParent = function() return parent end } end
local hub = frame("WFOHubFrame", frame("UIParent"))
local row = frame(nil, frame(nil, hub))
local tip = tipLike(row)
ns._SolidTip(tip)
check("infobulle d'une ligne de nos pages : aplat plein, sous le texte", on(tip) and ns._SolidTipPlate(tip).a == 1 and ns._SolidTipPlate(tip).layer == "BACKGROUND")
ns._SolidTip(tip)
check("deux affichages : un seul aplat créé", tip.made == 1, tip.made)
local cmp = tipLike(tip)
ns._SolidTip(cmp)
check("infobulle de comparaison : aplat elle aussi", on(cmp))
ns._SolidTipRestore(tip); ns._SolidTipRestore(cmp)
check("fermées : aplats retirés", not on(tip) and not on(cmp))
local other = tipLike(frame("ActionButton1", frame("UIParent")))
ns._SolidTip(other)
check("infobulle d'un bouton du jeu : rien n'est ajouté", other.made == 0)
local owner = row
local moving = tipLike(nil)
moving.GetOwner = function() return owner end
ns._SolidTip(moving); owner = frame("ActionButton1"); ns._SolidTip(moving)
check("passée sur un cadre du jeu : aplat retiré", not on(moving))
local bag = tipLike(frame(nil, frame("WFOLieux_Sacs")))
ns._SolidTip(bag)
check("fenêtre des sacs : aplat", on(bag))
local slot = tipLike(frame("CharacterLegsSlot", frame("PaperDollItemsFrame", frame("PaperDollFrame", frame("CharacterFrame", frame("UIParent"))))))
ns._SolidTip(slot)
check("fenêtre du personnage : aplat aussi", on(slot))
local insp = tipLike(frame("InspectLegsSlot", frame("InspectPaperDollFrame")))
ns._SolidTip(insp)
check("fenêtre d'inspection : aplat aussi", on(insp))
local sheet = tipLike(frame(nil, frame("FORGEVERTesObjets")))
ns._SolidTip(sheet)
check("nos fenêtres « FORGEVER… » : aplat aussi", on(sheet))
local bare = { GetOwner = function() return row end }
check("infobulle sans dessin possible : aucune erreur", pcall(ns._SolidTip, bare) and pcall(ns._SolidTipRestore, bare))
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("FOND DES INFOBULLES OK")
