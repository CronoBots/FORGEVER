-- Page Équipement › détail d'une pièce › « À faire » : composants avec leur icône, combien tu en as, et un clic qui
-- les cherche dans la fenêtre de l'hôtel des ventes du jeu (l'achat reste au joueur). Maj + clic : lien.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
ns:ShowHub("home")
local hub = WFOHubFrame

-- Torse sans enchantement ; conseil : Enchantement de plastron (Stats supérieures), 3 composants
local best = ns.EnchantByEffect(1891)
check("enchantement de test trouvé", best ~= nil)
ns.EnchantAdvice = function() return { { slot = 5, status = "missing", best = best } } end
ns.RecipeReagents = function() return { { id = 14344, n = 4 }, { id = 16203, n = 10 }, { id = 16204, n = 15 } } end
local NAMES = { [14344] = "Grand éclat brillant", [16203] = "Essence éternelle supérieure", [16204] = "Poussière d'illusion" }
local realInfo = GetItemInfo
local function info(id)
  if NAMES[id] then return NAMES[id], "|cffffffff|Hitem:" .. id .. "|h[" .. NAMES[id] .. "]|h|r", id == 14344 and 3 or 2 end
  return realInfo(id)
end
GetItemInfo = info; C_Item.GetItemInfo = info
GetItemCount = function(id) return id == 16204 and 20 or 0 end
C_Item.GetItemCount = nil
ns.AHPrice = function(_, id) return id == 14344 and 30000 or nil end

ns:ShowHub("gear")
hub.selKey = "slot:5"
ns:ShowHub("gear")
local p = hub.detail
local rows = {}
for _, r in ipairs(p.matRows or {}) do if r:IsShown() then rows[#rows + 1] = r end end
print("  en-tête :", p.matHead and p.matHead:GetText(), "|", p.matHint and p.matHint:GetText())
for _, r in ipairs(rows) do print("  ligne :", r.name:GetText(), "|", r.count:GetText()) end
check("une ligne par composant", #rows == 3)
check("en-tête « Composants » et aide « clic : chercher à l'HV »", p.matHead:IsShown() and p.matHead:GetText():find("Composants", 1, true)
  and p.matHint:IsShown() and p.matHint:GetText():find("HV", 1, true))
check("nom et quantité : « 4 × Grand éclat brillant »", rows[1] and rows[1].name:GetText() == "4 × Grand éclat brillant")
check("il en manque : « 0 / 4 » en rouge", rows[1] and rows[1].count:GetText():find("0 / 4", 1, true) and rows[1].count:GetText():find("ff6060", 1, true))
check("tu en as assez : « ✓ 20 » en vert", rows[3] and rows[3].count:GetText():find("✓ 20", 1, true) and rows[3].count:GetText():find("4dff66", 1, true))
check("icône de l'objet", rows[1] and rows[1].ic:GetTexture() ~= nil)
check("liseré de qualité autour de l'icône", rows[1] and rows[1].ib ~= nil)
check("prix de ce qui manque (prix inconnu signalé)", p.matFoot:IsShown() and p.matFoot:GetText():find("Il te manque pour", 1, true)
  and p.matFoot:GetText():find("prix inconnu pour 1", 1, true))
-- Le texte du bloc ne contient plus la liste en clair
local plain = false
for _, l in ipairs(p.lines) do if l.v:IsShown() and (l.v:GetText() or ""):find("Poussière d'illusion", 1, true) then plain = true end end
check("plus de liste en texte brut dans le bloc", not plain)
-- Lignes au-dessus des boutons du bas
local _, _, _, _, ry = rows[3]:GetPoint(1)
local limit = -(p:GetHeight() - (64 + 44 + 16))
check("dernière ligne au-dessus des boutons", not ns.isNum(ry) or not ns.isNum(p:GetHeight()) or p:GetHeight() <= 200 or ry - 20 >= limit)

-- Infobulle : l'objet, combien il en faut, le prix, les clics
GameTooltip:Hide()
local tipLines = {}
local realAdd = GameTooltip.AddLine
GameTooltip.AddLine = function(self, t, ...) tipLines[#tipLines + 1] = tostring(t); if realAdd then return realAdd(self, t, ...) end end
rows[1]:GetScript("OnEnter")(rows[1])
local tip = table.concat(tipLines, " | ")
print("  infobulle :", tip)
check("infobulle : il en faut 4, tu en as 0", tip:find("Il en faut 4", 1, true) and tip:find("tu en as 0", 1, true))
check("infobulle : prix vu à l'hôtel des ventes", tip:find("Prix vu à l'hôtel des ventes", 1, true))
check("infobulle : aide des clics", tip:find("Maj + clic", 1, true))
rows[1]:GetScript("OnLeave")(rows[1])
GameTooltip.AddLine = realAdd

-- Clic, hôtel des ventes fermé : message clair, rien d'autre
SCREEN = {}
AuctionHouseFrame, AuctionFrame = nil, nil
rows[1]:GetScript("OnClick")(rows[1])
local said = table.concat(SCREEN, " | ")
print("  discussion :", said)
check("HV fermé : « Ouvre l'hôtel des ventes… Grand éclat brillant »", said:find("Ouvre l'hôtel des ventes", 1, true) and said:find("Grand éclat brillant", 1, true))

-- Clic, hôtel des ventes ouvert : onglet Acheter, nom dans la recherche, recherche lancée
local searched, mode, started
AuctionHouseFrameDisplayMode = { Buy = "BUY" }
AuctionHouseFrame = {
  IsShown = function() return true end,
  SetDisplayMode = function(_, m) mode = m end,
  SearchBar = { SetSearchText = function(_, t) searched = t end, StartSearch = function() started = true end },
}
local ok = ns:SearchAH(14344)
rows[2]:GetScript("OnClick")(rows[2])
check("HV ouvert : recherche partie", ok == true and started == true)
check("HV ouvert : onglet Acheter et nom du composant cliqué", mode == "BUY" and searched == "Essence éternelle supérieure")

-- Ancienne fenêtre de l'hôtel des ventes
AuctionHouseFrame = nil
local typed, browsed
AuctionFrame = { IsShown = function() return true end }
BrowseName = { SetText = function(_, t) typed = t end }
AuctionFrameBrowse_Search = function() browsed = true end
rows[3]:GetScript("OnClick")(rows[3])
check("ancienne fenêtre : nom tapé et recherche lancée", typed == "Poussière d'illusion" and browsed == true)
AuctionFrame, BrowseName, AuctionFrameBrowse_Search = nil, nil, nil

-- Maj + clic : lien dans la discussion, pas de recherche
local linked
ChatEdit_InsertLink = function(l) linked = l; return true end
IsShiftKeyDown = function() return true end
browsed = nil
rows[1]:GetScript("OnClick")(rows[1])
IsShiftKeyDown = function() return false end
check("Maj + clic : lien de l'objet", linked and linked:find("item:14344", 1, true))

-- Tout est dans les sacs : « Tu as tout », pas d'aide ni de prix
GetItemCount = function() return 99 end
ns:RefreshHub()
check("tout possédé : « Tu as tout (sacs et banque) »", p.matHead:GetText():find("Tu as tout", 1, true) and not p.matHint:IsShown() and not p.matFoot:IsShown())

-- Étiquette courte (l'ancienne « Meilleur possible : enchantement / renf… » était coupée)
ns.EnchantAdvice = function() return { { slot = 5, status = "better", best = best, cur = ns.EnchantByEffect(928) } } end
ns:RefreshHub()
local tags = {}
for _, t in ipairs(p.tags) do if t:IsShown() then tags[#tags + 1] = t.text:GetText() end end
print("  étiquettes :", table.concat(tags, " | "))
local found = false
for _, t in ipairs(tags) do if t == "Bonus à améliorer" then found = true end end
check("étiquette « Bonus à améliorer »", found)

GetItemInfo = realInfo
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("COMPOSANTS CLIQUABLES OK") end
