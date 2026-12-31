-- Infobulle des listes (liste BiS de la page Équipement, classements…) :
--  - ancrée en « ANCHOR_PRESERVE » : le jeu ne la déplace plus pour caser ses comparaisons. En « ANCHOR_NONE », les
--    anneaux et bijoux (deux pièces portées à comparer) la faisaient disparaître ;
--  - ta pièce portée s'affiche comme objet porté, sans comparaison avec elle-même ;
--  - un autre objet, ou la pièce d'un membre de la guilde, garde son lien et la comparaison du jeu.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Infobulle imitée : ce qu'on lui demande
local log
local function reset() log = { anchors = {}, inv = {}, hyper = {}, hidden = 0 } end
reset()
GameTooltip.SetOwner = function(_, _, anchor) table.insert(log.anchors, anchor) end
GameTooltip.SetInventoryItem = function(_, unit, slot) table.insert(log.inv, unit .. ":" .. slot); return true end
GameTooltip.SetHyperlink = function(_, l) table.insert(log.hyper, l) end
local function shop() return { Hide = function() log.hidden = log.hidden + 1 end } end
GameTooltip.shoppingTooltips = { shop(), shop() }

-- Date figée avant l'ouverture des raids : le butin de raid passe devant ces pièces depuis
local T0 = os.time({ year = 2026, month = 12, day = 8, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end
ns:InvalidateCaches("profil")
ns:ShowHub("bislist")
local rows = {}
for _, r in ipairs(WFOHubFrame.rows or {}) do
  if r._shown and not r.isHead and r.data then rows[r.data.link or ("item:" .. tostring(r.data.id))] = r end
end
-- (description et comparaison : au survol de l'icône de la ligne seulement)
local function hover(r) reset(); r.iconHit:GetScript("OnEnter")(r.iconHit) end

-- Anneau que tu ne portes pas (1er de la liste) : lien du jeu, comparaison laissée au jeu
local julio = rows["item:19325"]
check("ligne « Anneau de Don Julio » trouvée", julio ~= nil)
reset(); julio:GetScript("OnEnter")(julio)
check("survol de la ligne hors de l'icône : surlignée, sans infobulle", julio.hover and #log.hyper == 0 and #log.inv == 0 and #log.anchors == 0)
julio:GetScript("OnLeave")(julio)
hover(julio)
check("ancrage conservé (ANCHOR_PRESERVE), jamais « sans ancre »", log.anchors[1] == "ANCHOR_PRESERVE")
check("anneau non porté : infobulle de son lien", log.hyper[1] == "item:19325" and #log.inv == 0)
check("anneau non porté : comparaison du jeu gardée", log.hidden == 0)

-- Ton anneau porté (ligne « porté », avec ton lien) : objet porté, pas de comparaison
-- (31/12/2026 : plus de ligne « ta pièce portée » dans une liste BiS ; une ligne qui porte ton lien, d'où qu'elle vienne)
local masonsLink = EQUIPPED[11]
local masons, keepData = julio, julio.data
julio.data = { id = ns.GetItemID(masonsLink), link = masonsLink }
check("une ligne avec le lien de ton anneau porté", masonsLink ~= nil)
hover(masons)
julio.data = keepData
check("anneau porté : infobulle de l'objet porté (emplacement 11)", log.inv[1] == "player:11" and #log.hyper == 0)
check("anneau porté : comparaisons masquées", log.hidden == 2)

-- Ta pièce portée dans le classement (ligne sans lien) : objet porté aussi
-- (29/12/2026 : la page ne montre plus que les choix des guides ; la pièce portée qu'ils citent est cherchée parmi eux)
local mask, maskSlot
for slot, l in pairs(EQUIPPED) do
  local r = rows["item:" .. tostring(ns.GetItemID(l))]
  if r and not r.data.link and not mask then mask, maskSlot = r, slot end
end
check("ligne d'une pièce portée citée par les guides (sans lien) trouvée", mask ~= nil)
hover(mask)
check("pièce portée sans lien : objet porté (son emplacement)", log.inv[1] == "player:" .. tostring(maskSlot) and #log.hyper == 0, tostring(log.inv[1]))

-- Même objet, autre exemplaire : pièce d'un membre (avec son enchantement) ou autre lien → son propre lien
local saved = julio.data
julio.data = { id = 13404, hyper = "item:13404:1234" }
hover(julio)
check("pièce d'un membre : son lien, pas ta pièce", log.hyper[1] == "item:13404:1234" and #log.inv == 0 and log.hidden == 0)
julio.data = { id = 13404, link = "|cff0070dd|Hitem:13404:999::::::::60:::::|h[x]|h|r" }
hover(julio)
check("autre exemplaire (autre lien) : son lien", log.hyper[1] == julio.data.link and #log.inv == 0)
julio.data = saved

if fails > 0 then os.exit(1) end
print("INFOBULLE DES LISTES OK")
